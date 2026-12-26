package com.lensguide.lensguide_vision

import io.flutter.embedding.engine.plugins.FlutterPlugin

/** LensguideVisionPlugin */
class LensguideVisionPlugin :
    FlutterPlugin,
    LensguideVisionPluginApi {
    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        LensguideVisionPluginApi.setUp(flutterPluginBinding.binaryMessenger, this)
    }

    override fun getPlatformVersion(): String = "Android ${android.os.Build.VERSION.RELEASE}"

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        LensguideVisionPluginApi.setUp(binding.binaryMessenger, null)
    }
}
