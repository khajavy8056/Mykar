package com.mykar.app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Activity اصلی اپ Mykar.
 * از FlutterFragmentActivity استفاده می‌شود تا local_auth (اثر انگشت) کار کند.
 */
class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.mykar.app/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "ping" -> result.success("pong")
                else -> result.notImplemented()
            }
        }
    }
}
