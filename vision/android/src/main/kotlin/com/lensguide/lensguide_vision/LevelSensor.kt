package com.lensguide.lensguide_vision

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import io.flutter.plugin.common.EventChannel
import kotlin.math.atan2
import kotlin.math.hypot

internal class RollFilter {
    private var previous: Double? = null
    fun update(x: Double, y: Double, z: Double): Double? {
        if (hypot(hypot(x,y),z) !in 8.0..11.5 || y < 4 || kotlin.math.abs(x) > y) {
            previous = null
            return null
        }
        val angle = Math.toDegrees(atan2(x,y))
        return (previous?.let { it + .25 * (angle - it) } ?: angle).also { previous = it }
    }
}

internal class LevelSensor(context: Context) : EventChannel.StreamHandler, SensorEventListener {
    private val manager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var sink: EventChannel.EventSink? = null
    private var filter = RollFilter()

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        val sensor = manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        if (sensor == null || !manager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)) {
            events.error("missing", "No accelerometer", null)
            return
        }
        filter = RollFilter()
        sink = events
    }

    override fun onSensorChanged(event: SensorEvent) {
        val v = event.values
        sink?.success(filter.update(v[0].toDouble(), v[1].toDouble(), v[2].toDouble()))
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
    override fun onCancel(arguments: Any?) {
        sink = null
        manager.unregisterListener(this)
    }
}
