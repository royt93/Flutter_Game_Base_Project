package com.galaxyjoy.roycasualkit

import android.app.ActivityManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, EXIT_INFO_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "recent") {
                    result.success(recentExits())
                } else {
                    result.notImplemented()
                }
            }
    }

    // Android 11+ keeps a short history of why this app's processes ended.
    // Older versions (and any failure) report an empty list, never an error.
    private fun recentExits(): List<Map<String, Any?>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return emptyList()
        return try {
            val manager = getSystemService(ACTIVITY_SERVICE) as ActivityManager
            manager.getHistoricalProcessExitReasons(null, 0, MAX_EXITS).map {
                mapOf(
                    "reason" to it.reason,
                    "description" to it.description,
                    "importance" to it.importance,
                    "rssKb" to it.rss,
                    "timestamp" to it.timestamp,
                )
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    private companion object {
        const val EXIT_INFO_CHANNEL = "roy_casual_kit_example/exit_info"
        const val MAX_EXITS = 5
    }
}
