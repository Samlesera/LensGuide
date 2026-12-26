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
    private var session: Session? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        session = Session(PoseEngine(binding.applicationContext))
        LensguideVisionPluginApi.setUp(binding.binaryMessenger, this)
    }

    override fun getPlatformVersion(): String = "Android ${android.os.Build.VERSION.RELEASE}"

    override suspend fun analyze(bytes: ByteArray): PoseFrame {
        val current = checkNotNull(session)
        return withContext(current.dispatcher) { current.engine.analyze(bytes) }
    }

    override suspend fun release() {
        val current = session ?: return
        withContext(current.dispatcher) { current.engine.close() }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        LensguideVisionPluginApi.setUp(binding.binaryMessenger, null)
        session?.let { current ->
            current.executor.execute { current.engine.close() }
            current.dispatcher.close()
        }
        session = null
    }
}
