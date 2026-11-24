import { createApp } from './app.js';
import { loadConfig } from './infrastructure/config.js';

async function main(): Promise<void> {
  // Validar antes de inicializar clientes evita arrancar con datos incompletos.
  const config = loadConfig(process.env);
  const app = await createApp(config);
  await app.listen(config.port, config.lessonCompletionTrial || config.teachingPilot ? '127.0.0.1' : '0.0.0.0');
  console.info(`API ApuGO iniciada en puerto ${config.port}.`);
}

main().catch(() => {
  console.error('No se pudo iniciar la API. Revisa la configuracion y el puerto.');
  process.exitCode = 1;
});
