package com.mindly.mindly

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.Calendar
import java.util.concurrent.Executors

/**
 * Native Android support for Mindly (Phase 2):
 *  - Usage Access permission status and settings shortcut
 *  - Installed launcher apps with names and icons
 *  - Per-app foreground time since local midnight (UsageStatsManager events)
 *
 * Nothing here blocks or modifies other apps. It only reads usage data for
 * the packages Flutter asks about.
 */
class MindlyNative(private val context: Context) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "com.mindly/native"
        private const val ICON_SIZE_PX = 96

        // UsageEvents.Event types. Numeric values are stable across API levels.
        private const val EVENT_RESUMED = 1          // MOVE_TO_FOREGROUND / ACTIVITY_RESUMED
        private const val EVENT_PAUSED = 2           // MOVE_TO_BACKGROUND / ACTIVITY_PAUSED
        private const val EVENT_SCREEN_OFF = 16      // SCREEN_NON_INTERACTIVE
        private const val EVENT_DEVICE_SHUTDOWN = 26 // DEVICE_SHUTDOWN
    }

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasUsageAccess" -> result.success(hasUsageAccess())
            "openUsageAccessSettings" -> result.success(openUsageAccessSettings())
            "getInstalledApps" -> runInBackground(result) { installedApps() }
            "getAppIcons" -> {
                val packages = call.argument<List<String>>("packages") ?: emptyList()
                runInBackground(result) { appIcons(packages) }
            }
            "getUsageToday" -> {
                if (!hasUsageAccess()) {
                    result.error("NO_PERMISSION", "Usage access not granted", null)
                    return
                }
                val packages = call.argument<List<String>>("packages") ?: emptyList()
                runInBackground(result) { usageToday(packages) }
            }
            "getUsageHistory" -> {
                if (!hasUsageAccess()) {
                    result.error("NO_PERMISSION", "Usage access not granted", null)
                    return
                }
                val packages = call.argument<List<String>>("packages") ?: emptyList()
                val days = (call.argument<Int>("days") ?: 7).coerceIn(1, 31)
                runInBackground(result) {
                    UsageReader.usageHistory(context, packages, days).map { (dayStart, usage) ->
                        mapOf("day" to dayStart, "usage" to usage)
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun runInBackground(result: MethodChannel.Result, work: () -> Any?) {
        executor.execute {
            try {
                val value = work()
                mainHandler.post { result.success(value) }
            } catch (e: Exception) {
                mainHandler.post { result.error("NATIVE_ERROR", e.message, null) }
            }
        }
    }

    // ---- Permission ------------------------------------------------------

    private fun hasUsageAccess(): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = checkUsageOp(appOps)
        return mode == AppOpsManager.MODE_ALLOWED
    }

    @Suppress("DEPRECATION")
    private fun checkUsageOp(appOps: AppOpsManager): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        } else {
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        }
    }

    private fun openUsageAccessSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            intent.data = Uri.parse("package:${context.packageName}")
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
            true
        } catch (e: Exception) {
            // Some devices do not accept the package URI; fall back to the generic screen.
            try {
                val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(intent)
                true
            } catch (e2: Exception) {
                false
            }
        }
    }

    // ---- Installed apps --------------------------------------------------

    @Suppress("DEPRECATION")
    private fun launcherActivities(): List<ResolveInfo> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val pm = context.packageManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            pm.queryIntentActivities(intent, 0)
        }
    }

    private fun installedApps(): List<Map<String, Any?>> {
        val pm = context.packageManager
        val seen = HashSet<String>()
        val apps = ArrayList<Map<String, Any?>>()
        for (info in launcherActivities()) {
            val pkg = info.activityInfo.packageName
            if (pkg == context.packageName || !seen.add(pkg)) continue
            val label = info.loadLabel(pm).toString()
            apps.add(
                mapOf(
                    "packageName" to pkg,
                    "name" to label,
                    "icon" to drawableToPng(info.loadIcon(pm))
                )
            )
        }
        return apps.sortedBy { (it["name"] as String).lowercase() }
    }

    private fun appIcons(packages: List<String>): Map<String, ByteArray> {
        val pm = context.packageManager
        val icons = HashMap<String, ByteArray>()
        for (pkg in packages) {
            try {
                val png = drawableToPng(pm.getApplicationIcon(pkg))
                if (png != null) icons[pkg] = png
            } catch (e: PackageManager.NameNotFoundException) {
                // App was uninstalled; skip it.
            }
        }
        return icons
    }

    private fun drawableToPng(drawable: Drawable): ByteArray? {
        return try {
            val bitmap = Bitmap.createBitmap(ICON_SIZE_PX, ICON_SIZE_PX, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            drawable.setBounds(0, 0, ICON_SIZE_PX, ICON_SIZE_PX)
            drawable.draw(canvas)
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            bitmap.recycle()
            out.toByteArray()
        } catch (e: Exception) {
            null
        }
    }

    // ---- Usage -----------------------------------------------------------

    /**
     * Foreground milliseconds per package since local midnight.
     *
     * Built from usage events: an app is "in use" while at least one of its
     * activities is resumed. Sessions are closed when the screen turns off or
     * the device shuts down, and any app still in the foreground is counted up
     * to now. Android may not report every event, so treat the result as an
     * accurate estimate, not an exact stopwatch.
     */
    private fun usageToday(packages: List<String>): Map<String, Long> {
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()

        val cal = Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY, 0)
        cal.set(Calendar.MINUTE, 0)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        val dayStart = cal.timeInMillis

        val wanted = packages.toHashSet()
        val totals = HashMap<String, Long>()
        val resumed = HashMap<String, MutableSet<String>>()
        val sessionStart = HashMap<String, Long>()

        fun closeSession(pkg: String, at: Long) {
            val start = sessionStart.remove(pkg)
            if (start != null && at > start) {
                totals[pkg] = (totals[pkg] ?: 0L) + (at - start)
            }
            resumed[pkg]?.clear()
        }

        val events = usm.queryEvents(dayStart, now)
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val type = event.eventType

            if (type == EVENT_SCREEN_OFF || type == EVENT_DEVICE_SHUTDOWN) {
                for (pkg in resumed.keys.toList()) closeSession(pkg, event.timeStamp)
                continue
            }

            val pkg = event.packageName ?: continue
            if (!wanted.contains(pkg)) continue
            val cls = event.className ?: ""

            if (type == EVENT_RESUMED) {
                val set = resumed.getOrPut(pkg) { HashSet() }
                if (set.isEmpty()) sessionStart[pkg] = event.timeStamp
                set.add(cls)
            } else if (type == EVENT_PAUSED) {
                val set = resumed[pkg]
                if (set != null && set.remove(cls) && set.isEmpty()) {
                    closeSession(pkg, event.timeStamp)
                }
            }
        }

        // Apps still in the foreground right now.
        for (pkg in resumed.keys.toList()) {
            if (resumed[pkg]?.isNotEmpty() == true) closeSession(pkg, now)
        }

        val result = HashMap<String, Long>()
        for (pkg in wanted) result[pkg] = totals[pkg] ?: 0L
        return result
    }
}
