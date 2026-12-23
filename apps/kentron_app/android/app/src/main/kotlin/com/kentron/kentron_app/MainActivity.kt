package com.kentron.kentron_app

import android.app.ActivityManager
import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kentron/memoria")
            .setMethodCallHandler { call, result ->
                if (call.method != "memoryInfo") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                val mi = ActivityManager.MemoryInfo()
                am.getMemoryInfo(mi)
                result.success(
                    mapOf(
                        "availMem" to mi.availMem,
                        "totalMem" to mi.totalMem,
                        "threshold" to mi.threshold,
                        "lowMemory" to mi.lowMemory,
                        "memoryClass" to am.memoryClass,
                        "largeMemoryClass" to am.largeMemoryClass,
                        "lowRamDevice" to am.isLowRamDevice,
                    )
                )
            }
    }
}
