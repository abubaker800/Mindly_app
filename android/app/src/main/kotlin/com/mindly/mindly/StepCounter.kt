package com.mindly.mindly

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Phase 4: step counting for "Walk 500 steps" style unlock tasks.
 *
 * Uses Android's hardware step counter (TYPE_STEP_COUNTER), which reports the
 * total steps since the phone was last restarted. Flutter remembers the value
 * when a task starts and counts the difference, so steps walked before the
 * task never count.
 *
 * Android 10+ requires the "Physical activity" permission (ACTIVITY_RECOGNITION).
 * It is only requested when the user starts a step task.
 */
class StepCounter(private val activity: Activity) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler, SensorEventListener {

    companion object {
        const val METHODS = "com.mindly/steps"
        const val EVENTS = "com.mindly/steps/events"
        private const val REQ_ACTIVITY = 4102
    }

    private val context: Context = activity.applicationContext
    private val sensorManager =
        context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val sensor: Sensor? = sensorManager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
    private var sink: EventChannel.EventSink? = null
    private var permissionResult: MethodChannel.Result? = null

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, METHODS).setMethodCallHandler(this)
        EventChannel(engine.dartExecutor.binaryMessenger, EVENTS).setStreamHandler(this)
    }

    private fun hasPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return true
        return context.checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) ==
            PackageManager.PERMISSION_GRANTED
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(
                mapOf("sensor" to (sensor != null), "permission" to hasPermission())
            )
            "requestPermission" -> requestPermission(result)
            else -> result.notImplemented()
        }
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (hasPermission()) {
            result.success(true)
            return
        }
        if (permissionResult != null) {
            result.error("BUSY", "A permission request is already open.", null)
            return
        }
        permissionResult = result
        activity.requestPermissions(arrayOf(Manifest.permission.ACTIVITY_RECOGNITION), REQ_ACTIVITY)
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQ_ACTIVITY) return
        val result = permissionResult ?: return
        permissionResult = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted && sink != null) startListening()
        result.success(granted)
    }

    // ---- Event stream: total steps since restart ------------------------------

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
        startListening()
    }

    override fun onCancel(arguments: Any?) {
        sensorManager.unregisterListener(this)
        sink = null
    }

    private fun startListening() {
        val s = sensor ?: return
        if (!hasPermission()) return
        sensorManager.unregisterListener(this)
        sensorManager.registerListener(this, s, SensorManager.SENSOR_DELAY_NORMAL)
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_STEP_COUNTER) return
        sink?.success(event.values[0].toLong())
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
}
