package com.mindly.mindly

import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Flutter bridge for the scroll counter and brain bubble (`com.mindly/scrolls`). */
class ScrollChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {

    private val store = ScrollStore(activity)

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.mindly/scrolls")
            .setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isEnabled" -> result.success(ScrollCounterService.isEnabled(activity))
            "openSettings" -> result.success(openAccessibilitySettings())
            "syncConfig" -> {
                val json = call.argument<String>("config") ?: ""
                if (json != store.configJson) store.configJson = json
                result.success(true)
            }
            "getHistory" -> {
                val days = (call.argument<Int>("days") ?: 7).coerceIn(1, ScrollStore.KEEP_DAYS)
                result.success(
                    store.history(days).map { (day, counts) ->
                        mapOf("day" to day, "counts" to counts)
                    }
                )
            }
            "clear" -> {
                store.clear()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    /** Opens Accessibility settings, highlighting Mindly where supported. */
    private fun openAccessibilitySettings(): Boolean {
        val component = ComponentName(activity, ScrollCounterService::class.java).flattenToString()
        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            // Scrolls to Mindly on many Android versions (ignored elsewhere).
            val args = Bundle().apply { putString(":settings:fragment_args_key", component) }
            putExtra(":settings:fragment_args_key", component)
            putExtra(":settings:show_fragment_args", args)
        }
        return try {
            activity.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
