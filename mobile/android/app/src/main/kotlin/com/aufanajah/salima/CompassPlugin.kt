package com.aufanajah.salima

import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.view.Display
import android.view.Surface
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.acos
import kotlin.math.atan2
import kotlin.math.sqrt

/** Arah HP dari utara magnetik, untuk `DeviceCompass` di Dart. */
class CompassPlugin :
    FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler, SensorEventListener {
    private lateinit var sensors: SensorManager
    private lateinit var displays: DisplayManager
    private lateinit var vibrator: Vibrator
    private lateinit var methods: MethodChannel
    private lateinit var readings: EventChannel

    private var sink: EventChannel.EventSink? = null
    private var usesRawSensors = false
    private var gravity: FloatArray? = null
    private var magnetic: FloatArray? = null
    private var status: Int? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
        displays = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        @Suppress("DEPRECATION")
        vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        methods = MethodChannel(binding.binaryMessenger, "salima/compass")
        methods.setMethodCallHandler(this)
        readings = EventChannel(binding.binaryMessenger, "salima/compass/readings")
        readings.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        readings.setStreamHandler(null)
        onCancel(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Tanpa magnetometer, sensor rotasi tidak tahu arah utara.
            "isAvailable" -> result.success(
                magnetometer() != null && (rotation() != null || accelerometer() != null),
            )
            "magneticField" -> {
                val field = GeomagneticField(
                    call.argument<Double>("latitude")!!.toFloat(),
                    call.argument<Double>("longitude")!!.toFloat(),
                    0f,
                    System.currentTimeMillis(),
                )
                result.success(
                    mapOf(
                        "declination" to field.declination.toDouble(),
                        // Nanotesla ke mikrotesla.
                        "strength" to field.fieldStrength / 1000.0,
                    ),
                )
            }
            "vibrate" -> {
                vibrate()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val rotation = rotation()
        usesRawSensors = rotation == null
        val orientation = rotation ?: accelerometer()
        val delay = SensorManager.SENSOR_DELAY_UI
        val started = orientation != null &&
            sensors.registerListener(this, orientation, delay) &&
            sensors.registerListener(this, magnetometer(), delay)
        if (!started) {
            onCancel(null)
            events.error("unavailable", "Sensor kompas tidak dapat dibaca", null)
            return
        }
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sensors.unregisterListener(this)
        sink = null
        gravity = null
        magnetic = null
        status = null
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD) status = accuracy
    }

    override fun onSensorChanged(event: SensorEvent) {
        when (event.sensor.type) {
            Sensor.TYPE_MAGNETIC_FIELD -> {
                status = event.accuracy
                magnetic = smooth(magnetic, event.values)
            }
            Sensor.TYPE_ACCELEROMETER -> {
                gravity = smooth(gravity, event.values)
                val matrix = FloatArray(9)
                val magnetic = magnetic
                if (usesRawSensors && magnetic != null &&
                    SensorManager.getRotationMatrix(matrix, null, gravity, magnetic)
                ) {
                    send(matrix, null)
                }
            }
            else -> {
                val matrix = FloatArray(9)
                // Sebagian HP lama menolak vektor yang lebih panjang dari 4.
                SensorManager.getRotationMatrixFromVector(matrix, event.values.copyOf(4))
                // Nilai kelima: perkiraan kesalahan arah dalam radian.
                val error = event.values.getOrNull(4)?.takeIf { it > 0 }
                send(matrix, error?.let { Math.toDegrees(it.toDouble()) })
            }
        }
    }

    private fun send(device: FloatArray, error: Double?) {
        // Sumbu HP disesuaikan dengan layar yang sedang diputar.
        val (x, y) = when (displays.getDisplay(Display.DEFAULT_DISPLAY)?.rotation) {
            Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
            Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
            Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
            else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
        }
        val screen = FloatArray(9)
        SensorManager.remapCoordinateSystem(device, x, y, screen)

        val heading = Math.toDegrees(atan2(screen[1], screen[4]).toDouble())
        val tilt = Math.toDegrees(acos(screen[8].coerceIn(-1f, 1f)).toDouble())
        sink?.success(
            mapOf(
                "heading" to (heading + 360) % 360,
                "tilt" to tilt,
                "error" to error,
                "status" to status,
                "field" to magnetic?.let { (x, y, z) -> sqrt(x * x + y * y + z * z).toDouble() },
            ),
        )
    }

    private fun vibrate() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(
                VibrationEffect.createOneShot(VIBRATION_MS, VibrationEffect.DEFAULT_AMPLITUDE),
            )
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(VIBRATION_MS)
        }
    }

    private fun smooth(previous: FloatArray?, next: FloatArray) = FloatArray(3) {
        if (previous == null) next[it] else previous[it] + 0.2f * (next[it] - previous[it])
    }

    private fun rotation() = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        ?: sensors.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)

    private fun accelerometer() = sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)

    private fun magnetometer() = sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)

    private companion object {
        const val VIBRATION_MS = 200L
    }
}
