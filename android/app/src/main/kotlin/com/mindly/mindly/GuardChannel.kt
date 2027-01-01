package com.mindly.mindly

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter bridge for Phase 3 (channel `com.mindly/guard`):
 * permissions, limit-guard config, temporary access and the
 * "time is over" screen requests coming from [GuardService].
 */
class GuardChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "com.mindly/guard"
        const val ACTION_SHOW_RESTRICTION = "com.mindly.action.SHOW_RESTRICTION"
        private const val EXTRA_PACKAGE = "mindly.package"
        private const val EXTRA_NAME = "mindly.name"
        private const val EXTRA_USED = "mindly.used"
        private const val EXTRA_LIMIT = "mindly.limit"
        private const val REQ_NOTIFICATIONS = 4101

        /** Intent that opens Mindly on the "time is over" screen for [app]. */
        fun restrictionIntent(context: Context, app: GuardApp, usedMinutes: Int): Intent {
            return Intent(context, MainActivity::class.java).apply {
                action = ACTION_SHOW_RESTRICTION
                putExtra(EXTRA_PACKAGE, app.packageName)
                putExtra(EXTRA_NAME, app.name)
                putExtra(EXTRA_USED, usedMinutes)
                putExtra(EXTRA_LIMIT, app.limitMinutes)
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                )
            }
        }
    }

    private val context: Context = activity.applicationContext
    private val store = GuardStore(context)
    private var channel: MethodChannel? = null
    private var pending: Map<String, Any>? = null
    private var permissionResult: MethodChannel.Result? = null

    fun register(engine: FlutterEngine) {
        val c = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        c.setMethodCallHandler(this)
        channel = c
    }

    /** Called with the launch intent and with every new intent. */
    fun handleIntent(intent: Intent?) {
        if (intent == null || intent.action != ACTION_SHOW_RESTRICTION) return
        val pkg = intent.getStringExtra(EXTRA_PACKAGE) ?: return
        val data: Map<String, Any> = mapOf(
            "packageName" to pkg,
            "name" to (intent.getStringExtra(EXTRA_NAME) ?: pkg),
            "usedMinutes" to intent.getIntExtra(EXTRA_USED, 0),
            "limitMinutes" to intent.getIntExtra(EXTRA_LIMIT, 0)
        )
        // Kept until Flutter asks for it, in case Flutter is still starting.
        pending = data
        channel?.invokeMethod("onRestriction", data)
        // Don't show it again if the activity is recreated with this intent.
        intent.action = Intent.ACTION_MAIN
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQ_NOTIFICATIONS) return
        val result = permissionResult ?: return
        permissionResult = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        result.success(granted && MindlyNotifications.canPost(context))
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getStatus" -> result.success(status())
            "requestNotificationPermission" -> requestNotifications(result)
            "openNotificationSettings" -> result.success(openNotificationSettings())
            "openOverlaySettings" -> result.success(openOverlaySettings())
            "openBatterySettings" -> result.success(openBatterySettings())
            "syncConfig" -> {
                store.configJson = call.argument<String>("config") ?: ""
                applyConfig()
                result.success(status())
            }
            "grantAccess" -> grantAccess(call, result)
            "goHome" -> result.success(goHome())
            "openApp" -> result.success(openApp(call.argument<String>("packageName")))
            "consumePendingRestriction" -> {
                val p = pending
                pending = null
                result.success(p)
            }
            else -> result.notImplemented()
        }
    }

    // ---- Status ----------------------------------------------------------

    private fun status(): Map<String, Any> {
        val now = System.currentTimeMillis()
        val cfg = store.config()
        return mapOf(
            "notificationsAllowed" to MindlyNotifications.canPost(context),
            "overlayAllowed" to canDrawOverlays(),
            "batteryUnrestricted" to isIgnoringBatteryOptimizations(),
            "running" to GuardService.isRunning,
            "grants" to store.activeGrants(now),
            "emergencyUsedToday" to store.emergencyUsedToday(),
            "emergencyPerDay" to cfg.emergencyPerDay,
            "emergencyMinutes" to cfg.emergencyMinutes
        )
    }

    private fun applyConfig() {
        val cfg = store.config()
        val shouldRun = cfg.enabled && cfg.apps.isNotEmpty() && UsageReader.hasUsageAccess(context)
        try {
            if (shouldRun && !GuardService.isRunning) {
                GuardService.start(context)
            } else if (!shouldRun && GuardService.isRunning) {
                GuardService.stop(context)
            }
        } catch (e: Exception) {
            // Starting may be refused if Mindly is not in the foreground; it is
            // retried the next time Flutter syncs (e.g. when the app resumes).
        }
    }

    // ---- Permissions -----------------------------------------------------

    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (!granted) {
                if (permissionResult != null) {
                    result.error("BUSY", "A permission request is already open.", null)
                    return
                }
                permissionResult = result
                activity.requestPermissions(
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQ_NOTIFICATIONS
                )
                return
            }
        }
        result.success(MindlyNotifications.canPost(context))
    }

    private fun openNotificationSettings(): Boolean {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.parse("package:${context.packageName}"))
        }
        return startSafely(intent)
    }

    private fun canDrawOverlays(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(context)
        } else {
            true
        }
    }

    private fun openOverlaySettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val withPackage = Intent(
            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
            Uri.parse("package:${context.packageName}")
        )
        return startSafely(withPackage) ||
            startSafely(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION))
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            pm.isIgnoringBatteryOptimizations(context.packageName)
        } else {
            true
        }
    }

    /** Opens the battery-optimization list (no special permission needed). */
    private fun openBatterySettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        return startSafely(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
    }

    // ---- Temporary access --------------------------------------------------

    private fun grantAccess(call: MethodCall, result: MethodChannel.Result) {
        val pkg = call.argument<String>("packageName")
        if (pkg.isNullOrEmpty()) {
            result.error("BAD_ARGS", "packageName is missing.", null)
            return
        }
        val kind = call.argument<String>("kind") ?: "emergency"
        val cfg = store.config()
        val minutes: Int
        if (kind == "emergency") {
            if (store.emergencyUsedToday() >= cfg.emergencyPerDay) {
                result.error("NO_EMERGENCY_LEFT", "No emergency access left today.", null)
                return
            }
            minutes = cfg.emergencyMinutes
            store.incrementEmergency()
        } else {
            // Phase 4: unlocked by completing a task (verified in Flutter).
            minutes = (call.argument<Int>("minutes") ?: 0).coerceIn(1, 120)
        }
        store.setGrant(pkg, System.currentTimeMillis() + minutes * 60_000L)
        result.success(status())
    }

    // ---- Navigation --------------------------------------------------------

    private fun goHome(): Boolean {
        val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        return startSafely(home)
    }

    private fun openApp(pkg: String?): Boolean {
        if (pkg.isNullOrEmpty()) return false
        val launch = context.packageManager.getLaunchIntentForPackage(pkg) ?: return false
        return startSafely(launch)
    }

    private fun startSafely(intent: Intent): Boolean {
        return try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
