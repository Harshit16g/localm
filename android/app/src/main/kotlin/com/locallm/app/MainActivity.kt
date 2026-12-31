package com.locallm.app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant

class MainActivity : FlutterFragmentActivity() {
    private var cactusChannel: CactusEngineChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        GeneratedPluginRegistrant.registerWith(flutterEngine)
        val handler = CactusEngineChannel(applicationContext)
        cactusChannel = handler
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CactusEngineChannel.CHANNEL_NAME,
        ).setMethodCallHandler(handler)
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= TRIM_MEMORY_RUNNING_LOW) {
            cactusChannel?.onTrimMemory(level)
        }
    }

    override fun onDestroy() {
        cactusChannel?.dispose()
        cactusChannel = null
        super.onDestroy()
    }
}
