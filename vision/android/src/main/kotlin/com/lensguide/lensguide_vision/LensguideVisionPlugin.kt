package com.lensguide.lensguide_vision

import io.flutter.embedding.engine.plugins.FlutterPlugin
import java.util.concurrent.Executors
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.withContext

class LensguideVisionPlugin : FlutterPlugin, LensguideVisionPluginApi {
    private class Session(val engine: PoseEngine) {
        val executor = Executors.newSingleThreadExecutor()
        val dispatcher = executor.asCoroutineDispatcher()
    }
    private var channel: io.flutter.plugin.common.EventChannel? = null
    private var level: LevelSensor? = null
    private var session: Session? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        level = LevelSensor(binding.applicationContext)
        channel = io.flutter.plugin.common.EventChannel(binding.binaryMessenger, "lensguide/roll")
        channel?.setStreamHandler(level)
        session = Session(PoseEngine(binding.applicationContext))
        LensguideVisionPluginApi.setUp(binding.binaryMessenger, this)
    }

    override fun getPlatformVersion(): String = "Android ${android.os.Build.VERSION.RELEASE}"

    override suspend fun analyze(bytes: ByteArray): PoseFrame {
        val current = checkNotNull(session)
        return withContext(current.dispatcher) { current.engine.analyze(bytes) }
    }

    override suspend fun video(frame: CameraFrame): PoseFrame {
        val current = checkNotNull(session)
        return withContext(current.dispatcher) { current.engine.video(frame) }
    }

    override suspend fun closeVideo() {
        val current = session ?: return
        withContext(current.dispatcher) { current.engine.closeVideo() }
    }

    override suspend fun release() {
        val current = session ?: return
        withContext(current.dispatcher) { current.engine.closeImage() }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        LensguideVisionPluginApi.setUp(binding.binaryMessenger, null)
        channel?.setStreamHandler(null)
        level?.onCancel(null)
        level = null
        channel = null
        session?.let { current ->
            current.executor.execute { current.engine.close() }
            current.dispatcher.close()
        }
        session = null
    }
}
