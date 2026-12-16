package com.example.flowforge

import android.os.StatFs
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.flowforge/storage"
        ).setMethodCallHandler { call, result ->
            if (call.method == "getFreeBytes") {
                val path = call.argument<String>("path")
                if (path.isNullOrBlank()) {
                    result.error("INVALID_PATH", "Path is required", null)
                } else {
                    try {
                        val stat = StatFs(path)
                        result.success(stat.availableBytes)
                    } catch (e: Exception) {
                        result.error("STATFS_ERROR", e.message, null)
                    }
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
