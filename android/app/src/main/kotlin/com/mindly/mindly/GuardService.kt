package com.mindly.mindly

import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.PowerManager
import android.provider.Settings

/**
 * Phase 3 limit guard: a foreground service that, while the screen is on,
 * checks every couple of seconds which app is in front and:
 *
 *  1. sends warnings before a monitored app's daily limit runs out,
 *  2. notifies once when the limit is reached,
 *  3. shows Mindly's "time is over" screen when an over-limit app is opened
 *     (needs "Display over other apps"; otherwise a notification is used),
 *  4. respects temporary access (emergency access now, task unlocks in Phase 4).
 *
 * It cannot and does not force-close other apps. Android shows a permanent
 * notification while it runs, so the monitoring is always visible.
 */
class GuardService : Service() {

    companion object {
        private const val ACTION_START = "com.mindly.guard.START"
        private const val ACTION_STOP = "com.mindly.guard.STOP"

        private const val TICK_MS = 2_000L               // check interval, screen on
        private const val IDLE_TICK_MS = 5_000L          // screen off / nothing to do
        private const val USAGE_REFRESH_MS = 20_000L     // full usage recount
        private const val ONGOING_UPDATE_MS = 15_000L    // ongoing notification text
        private const val RELAUNCH_GAP_MS = 4_000L       // between "time is over" screens
        private const val REMINDER_GAP_MS = 60_000L      // between fallback notifications
        private const val FIRST_LOOKBACK_MS = 60 * 60_000L

        /** True while the service is running in this process. */
        @Volatile
        var isRunning = false

        fun start(context: Context) {
            val intent = Intent(context, GuardService::class.java).setAction(ACTION_START)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, GuardService::class.java))
        }
    }

    private lateinit var thread: HandlerThread
    private lateinit var handler: Handler
    private lateinit var store: GuardStore

    private var configRaw: String? = null
    private var config = GuardConfig.EMPTY
    private var dayKey = ""

    private var foreground: String? = null
    private var lastEventQuery = 0L

    private var usageCache: Map<String, Long> = emptyMap()
    private var usageCachedAt = 0L
    private var usageCachedFor: String? = null

    private val lastRestrictionLaunch = HashMap<String, Long>()
    private val lastReminder = HashMap<String, Long>()
    private var lastOngoingText = ""
    private var lastOngoingAt = 0L

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        store = GuardStore(this)
        MindlyNotifications.ensureChannels(this)
        thread = HandlerThread("mindly-guard")
        thread.start()
        handler = Handler(thread.looper)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Must enter the foreground promptly after startForegroundService().
        if (!enterForeground()) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }
        val cfg = store.config()
        if (!cfg.enabled || cfg.apps.isEmpty()) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (!isRunning) {
            isRunning = true
            handler.post(tick)
        }
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacksAndMessages(null)
        thread.quitSafely()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        super.onDestroy()
    }

    private fun enterForeground(): Boolean {
        val notification = MindlyNotifications.ongoing(this, "Starting…")
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    MindlyNotifications.ONGOING_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                )
            } else {
                startForeground(MindlyNotifications.ONGOING_ID, notification)
            }
            true
        } catch (e: Exception) {
            // e.g. ForegroundServiceStartNotAllowedException when started from the background.
            false
        }
    }

    private val tick = object : Runnable {
        override fun run() {
            val next = try {
                check()
            } catch (e: Exception) {
                IDLE_TICK_MS
            }
            if (isRunning) handler.postDelayed(this, next)
        }
    }

    /** One check. Returns the delay until the next one. */
    private fun check(): Long {
        val now = System.currentTimeMillis()

        val raw = store.configJson
        if (raw != configRaw) {
            configRaw = raw
            config = GuardConfig.fromJson(raw)
            usageCachedAt = 0L
            LimitOverlay.blocked.clear()
            ScrollCounterService.instance?.hideLimitOverlay()
        }
        if (!config.enabled || config.apps.isEmpty()) {
            stopSelf()
            return IDLE_TICK_MS
        }

        val today = GuardStore.today()
        if (today != dayKey) {
            dayKey = today
            usageCachedAt = 0L
            lastRestrictionLaunch.clear()
            lastReminder.clear()
            LimitOverlay.blocked.clear()
            store.cleanup(now)
        }

        if (!UsageReader.hasUsageAccess(this)) {
            updateOngoing("Usage access is off. Open Mindly to turn it back on.", now, true)
            return IDLE_TICK_MS
        }

        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (!power.isInteractive) {
            foreground = null
            return IDLE_TICK_MS
        }

        // Which app is in front?
        val from = if (lastEventQuery == 0L) now - FIRST_LOOKBACK_MS else lastEventQuery - 1_000L
        foreground = UsageReader.foregroundBetween(this, from, now, foreground)
        lastEventQuery = now

        val apps = config.apps.associateBy { it.packageName }
        val pkg = foreground
        val app = if (pkg != null) apps[pkg] else null

        // Recount usage periodically, and whenever the foreground app changes.
        if (now - usageCachedAt > USAGE_REFRESH_MS || pkg != usageCachedFor) {
            usageCache = UsageReader.usageToday(this, apps.keys)
            usageCachedAt = now
            usageCachedFor = pkg
        }

        if (app == null) {
            ScrollCounterService.instance?.hideLimitOverlay()
            updateOngoing(summary(null, 0L), now, false)
            return TICK_MS
        }

        // Cached total plus the time spent in this app since the recount.
        val usedMs = (usageCache[app.packageName] ?: 0L) + (now - usageCachedAt)
        val remainingMs = app.limitMinutes * 60_000L - usedMs
        updateOngoing(summary(app, remainingMs), now, false)

        if (remainingMs > 0) {
            LimitOverlay.blocked.remove(app.packageName)
            checkWarnings(app, remainingMs)
        } else {
            handleOverLimit(app, usedMs, now)
        }
        return TICK_MS
    }

    private fun checkWarnings(app: GuardApp, remainingMs: Long) {
        val crossed = config.warningMinutes.filter { remainingMs <= it * 60_000L }
        if (crossed.isEmpty()) return
        val fresh = crossed.filter { !store.wasSent("warn:${app.packageName}:$it") }
        if (fresh.isEmpty()) return
        // If several thresholds were crossed at once, notify only once.
        for (minutes in crossed) store.markSent("warn:${app.packageName}:$minutes")

        val minutesLeft = ((remainingMs + 59_999L) / 60_000L).toInt()
        val unit = if (minutesLeft == 1) "minute" else "minutes"
        MindlyNotifications.alert(
            this,
            ("warn" + app.packageName).hashCode(),
            "${app.name}: $minutesLeft $unit left today",
            "Your ${formatMinutes(app.limitMinutes)} daily limit for ${app.name} is almost " +
                "used up. A good moment to wrap up.",
            MindlyNotifications.openAppIntent(this, app.packageName.hashCode(), null)
        )
    }

    private fun handleOverLimit(app: GuardApp, usedMs: Long, now: Long) {
        // Temporary access (emergency access, or task unlocks from Phase 4).
        val grant = store.grantExpiry(app.packageName)
        if (grant > now) {
            LimitOverlay.blocked.remove(app.packageName)
            ScrollCounterService.instance?.hideLimitOverlay()
            if (grant - now <= 60_000L && !store.wasSent("grant-end:${app.packageName}:$grant")) {
                store.markSent("grant-end:${app.packageName}:$grant")
                MindlyNotifications.alert(
                    this,
                    ("grant" + app.packageName).hashCode(),
                    "${app.name} access ends in 1 minute",
                    "Your temporary access is almost over.",
                    MindlyNotifications.openAppIntent(this, app.packageName.hashCode(), null)
                )
            }
            return
        }

        val usedMinutes = (usedMs / 60_000L).toInt()
        val restriction = GuardChannel.restrictionIntent(this, app, usedMinutes)
        val contentIntent =
            MindlyNotifications.openAppIntent(this, ("limit" + app.packageName).hashCode(), restriction)

        if (!store.wasSent("limit:${app.packageName}")) {
            store.markSent("limit:${app.packageName}")
            MindlyNotifications.alert(
                this,
                ("limit" + app.packageName).hashCode(),
                "Your scrolling time is over!",
                "You've used today's ${formatMinutes(app.limitMinutes)} for ${app.name}. " +
                    "Take a break or do a quick task.",
                contentIntent
            )
        }

        // Preferred: draw the message ourselves through the accessibility service.
        // It is not blocked by Android's background-start rules, so it always appears.
        val a11y = ScrollCounterService.instance
        val info = LimitOverlay.Info(app.packageName, app.name, usedMinutes, app.limitMinutes, restriction)
        LimitOverlay.blocked[app.packageName] = info
        if (a11y != null) {
            a11y.showLimitOverlay(info)
            return
        }

        if (canDrawOverlays()) {
            val last = lastRestrictionLaunch[app.packageName] ?: 0L
            if (now - last >= RELAUNCH_GAP_MS) {
                lastRestrictionLaunch[app.packageName] = now
                try {
                    startActivity(restriction)
                } catch (e: Exception) {
                    // Some devices block this; the notification above still informs the user.
                }
            }
        } else {
            // Without "Display over other apps" Android won't let us open a screen
            // from the background, so repeat a reminder notification instead.
            val last = lastReminder[app.packageName] ?: 0L
            if (now - last >= REMINDER_GAP_MS) {
                lastReminder[app.packageName] = now
                if (last != 0L) {
                    MindlyNotifications.alert(
                        this,
                        ("limit" + app.packageName).hashCode(),
                        "${app.name} is over today's limit",
                        "Tap to open Mindly and choose what to do next.",
                        contentIntent
                    )
                }
            }
        }
    }

    private fun canDrawOverlays(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }
    }

    private fun summary(app: GuardApp?, remainingMs: Long): String {
        val count = config.apps.size
        val base = "Watching $count ${if (count == 1) "app" else "apps"}"
        if (app == null) return base
        if (remainingMs <= 0) return "$base · ${app.name}: limit reached"
        val minutes = ((remainingMs + 59_999L) / 60_000L).toInt()
        return "$base · ${app.name}: ${formatMinutes(minutes)} left"
    }

    private fun updateOngoing(text: String, now: Long, force: Boolean) {
        if (text == lastOngoingText) return
        if (!force && now - lastOngoingAt < ONGOING_UPDATE_MS && !lastOngoingText.startsWith("Starting")) {
            // Keep updates infrequent, but always show a change of app promptly.
            val sameApp = lastOngoingText.substringAfter("· ", "").substringBefore(":") ==
                text.substringAfter("· ", "").substringBefore(":")
            if (sameApp) return
        }
        lastOngoingText = text
        lastOngoingAt = now
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            nm.notify(MindlyNotifications.ONGOING_ID, MindlyNotifications.ongoing(this, text))
        } catch (e: SecurityException) {
            // Notifications not permitted; the service keeps working without the update.
        }
    }

    private fun formatMinutes(minutes: Int): String {
        if (minutes < 60) return "${minutes}m"
        val h = minutes / 60
        val m = minutes % 60
        return if (m == 0) "${h}h" else "${h}h ${m}m"
    }
}
