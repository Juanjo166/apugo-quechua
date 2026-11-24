package com.example.duolingo_clone

import android.content.pm.ApplicationInfo
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val debuggable = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (!debuggable || !packageName.endsWith(".emulator")) return

        val emulator = Build.HARDWARE in setOf("ranchu", "goldfish")
        val journal by lazy { RewardsTrialJournal(applicationContext) }
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "apugo/rewards_trial", io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue())
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAndroidEmulator" -> result.success(emulator)
                    "journalRead", "journalCompareAndSet" -> {
                        val scope = call.argument<String>("scope")
                        if (!emulator || scope.isNullOrEmpty() || scope.length > 512) {
                            result.error("journal_unavailable", "Trial journal unavailable", null)
                        } else {
                            try {
                                if (call.method == "journalRead") result.success(journal.read(scope))
                                else result.success(journal.compareAndSet(scope, call.argument<String>("expected"),
                                    call.argument<String>("replacement")))
                            } catch (_: Exception) {
                                result.error("journal_unavailable", "Trial journal unavailable", null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
