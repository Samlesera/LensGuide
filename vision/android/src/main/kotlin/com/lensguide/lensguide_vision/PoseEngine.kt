package com.lensguide.lensguide_vision

import android.content.Context
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.core.Delegate
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarker
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer

internal object InputPolicy {
    fun checkSize(bytes: Int) = require(bytes in 1..(20 * 1024 * 1024)) { "Expected 1 byte to 20 MiB" }
    fun dimensions(w: Int, h: Int): Pair<Int, Int> {
        require(w > 0 && h > 0 && w.toLong() * h <= 100_000_000)
        val scale = minOf(1.0, 1600.0 / maxOf(w, h))
        return maxOf(1, (w * scale).toInt()) to maxOf(1, (h * scale).toInt())
    }
}

// Confined to the plugin's single worker, including creation and teardown.
internal class PoseEngine(private val context: Context) {
    private var detector: PoseLandmarker? = null

    fun close() {
        val old = detector
        detector = null
        old?.close()
    }

    private fun create(): PoseLandmarker {
        val base = BaseOptions.builder().setDelegate(Delegate.CPU)
            .setModelAssetPath("pose_landmarker_lite.task").build()
        val options = PoseLandmarker.PoseLandmarkerOptions.builder()
            .setBaseOptions(base).setRunningMode(RunningMode.IMAGE)
            .setNumPoses(1).setMinPoseDetectionConfidence(0.5f)
            .setMinPosePresenceConfidence(0.5f).build()
        return PoseLandmarker.createFromOptions(context, options)
    }

    fun analyze(bytes: ByteArray): PoseFrame {
        InputPolicy.checkSize(bytes.size)
        // ImageDecoder applies EXIF orientation. Return the same pixels for painting.
        val source = ImageDecoder.createSource(ByteBuffer.wrap(bytes))
        val bitmap = ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
            val (w, h) = InputPolicy.dimensions(info.size.width, info.size.height)
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.setTargetSize(w, h)
            decoder.setTargetColorSpace(android.graphics.ColorSpace.get(android.graphics.ColorSpace.Named.SRGB))
        }
        try {
            var initUs = 0L
            val model = detector ?: run {
                val start = System.nanoTime()
                create().also {
                    initUs = (System.nanoTime() - start) / 1000
                    detector = it
                }
            }
            val preview = ByteArrayOutputStream()
            check(bitmap.compress(Bitmap.CompressFormat.PNG, 100, preview))
            val image = BitmapImageBuilder(bitmap).build()
            try {
                val start = System.nanoTime()
                val result = model.detect(image)
                val detectUs = (System.nanoTime() - start) / 1000
                val points = result.landmarks().firstOrNull().orEmpty().map {
                    PosePoint(it.x().toDouble(), it.y().toDouble(), it.z().toDouble(),
                        it.visibility().orElse(null)?.toDouble(), it.presence().orElse(null)?.toDouble())
                }
                val world = result.worldLandmarks().firstOrNull().orEmpty().map {
                    PosePoint(it.x().toDouble(), it.y().toDouble(), it.z().toDouble(),
                        it.visibility().orElse(null)?.toDouble(), it.presence().orElse(null)?.toDouble())
                }
                val tick = System.nanoTime()
                val grid = Bitmap.createScaledBitmap(bitmap, 64, 64, true)
                val pixels = IntArray(4096)
                grid.getPixels(pixels, 0, 64, 0, 0, 64, 64)
                if (grid !== bitmap) grid.recycle()
                val luma = ByteArray(4096) {
                    val c = pixels[it]
                    ((77 * ((c shr 16) and 255) + 150 * ((c shr 8) and 255) +
                        29 * (c and 255)) shr 8).toByte()
                }
                val sampleUs = (System.nanoTime() - tick) / 1000
                return PoseFrame(preview.toByteArray(), bitmap.width.toLong(), bitmap.height.toLong(),
                    points, world, initUs, detectUs, luma, sampleUs)
            } finally { image.close() }
        } finally { bitmap.recycle() }
    }
}
