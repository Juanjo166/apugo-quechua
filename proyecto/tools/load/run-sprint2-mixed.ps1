param([Parameter(Mandatory = $true)][string]$K6)

$ErrorActionPreference = 'Stop'
if ($env:APUGO_CONFIRM_LOCAL_LOAD -ne 'local-mixed' -or !$env:APUGO_MIXED_DATABASE_URL) {
  throw 'Configura la confirmacion y la URL PostgreSQL del laboratorio EQ-03.'
}

$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$k6Path = (Get-Command $K6 -CommandType Application | Select-Object -First 1).Source
$nodePath = (Get-Command node.exe -CommandType Application | Select-Object -First 1).Source
$relativeOutput = 'build/eq03-full-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
$output = (New-Item -ItemType Directory -Path (Join-Path $root $relativeOutput)).FullName
$statusPath = Join-Path $output 'status.jsonl'

function Write-LabStatus($event, $replicas, $code = $null) {
  $status = [ordered]@{ time = (Get-Date).ToString('o'); event = $event; replicas = $replicas }
  if ($null -ne $code) { $status.code = $code }
  $status | ConvertTo-Json -Compress | Add-Content -LiteralPath $statusPath -Encoding ASCII
}

$failed = $false
foreach ($replicas in 1, 2) {
  $labLog = Join-Path $output "$replicas-lab.log"
  $lab = $null
  try {
    Write-LabStatus 'starting' $replicas
    $lab = Start-Process -FilePath $nodePath -WorkingDirectory (Join-Path $root 'backend') `
      -ArgumentList @('test/mixed-load-lab.manual.mjs', "$replicas") -WindowStyle Hidden -PassThru `
      -RedirectStandardOutput $labLog -RedirectStandardError (Join-Path $output "$replicas-lab.stderr")
    $deadline = (Get-Date).AddSeconds(20)
    do {
      if ($lab.HasExited) { throw 'El laboratorio termino antes de iniciar.' }
      $ready = Select-String -LiteralPath $labLog -SimpleMatch 'Laboratorio EQ-03 listo' -Quiet
      if (!$ready) { Start-Sleep -Milliseconds 250 }
    } until ($ready -or (Get-Date) -ge $deadline)
    if (!$ready) { throw 'El laboratorio no quedo listo.' }

    Write-LabStatus 'running' $replicas
    $load = Start-Process -FilePath $k6Path -WorkingDirectory $root -WindowStyle Hidden -PassThru `
      -ArgumentList @('run', '--quiet', "--summary-export=$relativeOutput/$replicas-summary.json",
        '-e', 'APUGO_CONFIRM_LOCAL_LOAD=local-mixed', '-e', 'APUGO_LOAD_PROFILE=eq03',
        '-e', "APUGO_LOAD_REPLICAS=$replicas", 'tools/load/sprint2-mixed.k6.js') `
      -RedirectStandardOutput (Join-Path $output "$replicas-k6.log") `
      -RedirectStandardError (Join-Path $output "$replicas-k6.stderr")
    # Keep the process handle open so Windows PowerShell retains the exit code.
    $null = $load.Handle
    $load.WaitForExit()
    $code = $load.ExitCode
    if ($null -eq $code) { throw 'No fue posible registrar el codigo de salida de k6.' }

    Write-LabStatus 'finished' $replicas $code
    if ($code -ne 0) { $failed = $true }
  } catch {
    Write-LabStatus 'runner-error' $replicas
    throw
  } finally {
    if ($lab -and !$lab.HasExited) { Stop-Process -InputObject $lab -ErrorAction SilentlyContinue }
    Start-Sleep -Seconds 2
  }
}
Write-LabStatus 'complete' 0
if ($failed) { exit 1 }
