package org.rescuemesh.device

import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.display.DisplayManager
import android.view.Display
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs

/** Smaller changes cannot be seen, and would only use the battery. */
private const val SMALLEST_CHANGE = 1.0

/**
 * Says in which direction the top of the screen points, in degrees from north over
 * east. It measures only while somebody listens, and ends at once on a phone without
 * a compass.
 */
internal class Compass(private val context: Context) :
    EventChannel.StreamHandler,
    SensorEventListener {
    private val sensors get() = context.getSystemService(SensorManager::class.java)
    private val screen get() = context.getSystemService(DisplayManager::class.java)
        .getDisplay(Display.DEFAULT_DISPLAY)
    private var events: EventChannel.EventSink? = null

    /** How far the needle is away from north here. */
    private var declination = 0f
    private var last: Pair<Double, Boolean>? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (sensor == null) {
            events.endOfStream()
            return
        }
        this.events = events
        last = null
        val (latitude, longitude) = (arguments as List<*>).map { (it as Double).toFloat() }
        declination =
            GeomagneticField(latitude, longitude, 0f, System.currentTimeMillis()).declination
        sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    override fun onCancel(arguments: Any?) {
        if (events == null) return
        events = null
        sensors.unregisterListener(this)
    }

    override fun onSensorChanged(event: SensorEvent) {
        val turned = FloatArray(9)
        SensorManager.getRotationMatrixFromVector(turned, event.values)
        val (x, y) = when (screen?.rotation) {
            Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
            Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
            Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
            else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
        }
        val upright = FloatArray(9)
        SensorManager.remapCoordinateSystem(turned, x, y, upright)
        val angles = SensorManager.getOrientation(upright, FloatArray(3))
        val degrees = (Math.toDegrees(angles[0].toDouble()) + declination + 720) % 360
        val isExact = event.accuracy >= SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM
        tell(degrees, isExact)
    }

    private fun tell(degrees: Double, isExact: Boolean) {
        last?.let { (before, wasExact) ->
            val change = abs((degrees - before + 540) % 360 - 180)
            if (change < SMALLEST_CHANGE && wasExact == isExact) return
        }
        last = degrees to isExact
        events?.success(mapOf("degrees" to degrees, "isExact" to isExact))
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
}
