package com.example.ramadan_assistant

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.SystemClock
import io.flutter.plugin.common.EventChannel

/**
 * Streams the phone's step counter to Dart while the Sa'i screen listens:
 * `{atMs, total}`, where `total` is the counter's running total and `atMs`
 * the wall-clock time the step was taken (not when it was delivered, which
 * can be later on phones that batch the sensor).
 *
 * Needs ACTIVITY_RECOGNITION on Android 10+; Dart asks for it first.
 */
class StepCounterBridge(context: Context) : EventChannel.StreamHandler, SensorEventListener {
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var sink: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val counter = sensors.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (counter == null) {
            events.error("no_step_counter", "This phone has no step counter", null)
            return
        }
        sink = events
        // No report latency: each step should arrive as it happens.
        if (!sensors.registerListener(this, counter, SensorManager.SENSOR_DELAY_UI, 0)) {
            sink = null
            events.error("step_counter_refused", "The step counter could not be started", null)
        }
    }

    override fun onCancel(arguments: Any?) {
        sensors.unregisterListener(this)
        sink = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        // Sensor time is nanoseconds since boot; turn it into the wall-clock
        // time of the step itself. A wild value falls back to now.
        val ageMs = (SystemClock.elapsedRealtimeNanos() - event.timestamp) / 1_000_000
        val atMs = System.currentTimeMillis() - (if (ageMs in 0..600_000) ageMs else 0)
        sink?.success(mapOf("atMs" to atMs, "total" to event.values[0].toLong()))
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
}
