package com.mindly.mindly

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.ComponentName
import android.content.Intent
import android.content.Context
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import java.util.Calendar
import android.view.accessibility.AccessibilityEvent

/**
 * Mindly's scroll counter (optional, turned on by the user in Android's
 * Accessibility settings after an explanation in the app).
 *
 * What it uses from each accessibility event: only the app it came from and
 * whether it was a scroll or a window change. It cannot read screen content
 * (canRetrieveWindowContent is false) and never looks at text.
 *
 * - Counts scrolls in the apps the user chose. A swipe produces a burst of
 *   scroll events; a burst counts as one scroll.
 * - Shows the floating brain while one of those apps is open, with today's
 *   count and a mood based on it (minus energy restored by completed tasks).
 */
class ScrollCounterService : AccessibilityService(), SharedPreferences.OnSharedPreferenceChangeListener {

    companion object {
        /** Scroll events closer together than this belong to the same swipe. */
        private const val BURST_GAP_MS = 650L

        /** Packages whose windows don't mean "the user left the app". */
        private val PASS_THROUGH = setOf("com.android.systemui", "android")

        /** Wait this long before hiding, so popups from other apps don't make the brain vanish. */
        private const val HIDE_DELAY_MS = 900L

        /** The running service, so GuardService can ask it to show the "time is over" screen. */
        @Volatile
        var instance: ScrollCounterService? = null

        fun isEnabled(context: Context): Boolean {
            val enabled = Settings.Secure.getString(
                context.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val me = ComponentName(context, ScrollCounterService::class.java)
            return enabled.split(':').any {
                ComponentName.unflattenFromString(it) == me
            }
        }
    }

    private lateinit var store: ScrollStore
    private lateinit var bubble: BrainBubble
    private lateinit var overlay: LimitOverlay
    private val main = Handler(Looper.getMainLooper())
    private val hideRunnable = Runnable { confirmLeft() }
    private lateinit var prefs: SharedPreferences
    private var config = ScrollConfig.EMPTY
    private var foreground: String? = null
    private val lastScrollAt = HashMap<String, Long>()

    override fun onServiceConnected() {
        super.onServiceConnected()
        store = ScrollStore(this)
        bubble = BrainBubble(this)
        overlay = LimitOverlay(this)
        instance = this
        prefs = getSharedPreferences("mindly_scrolls", Context.MODE_PRIVATE)
        prefs.registerOnSharedPreferenceChangeListener(this)
        config = store.config()
        store.cleanup()

        serviceInfo = serviceInfo.apply {
            eventTypes = AccessibilityEvent.TYPE_VIEW_SCROLLED or
                AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            notificationTimeout = 100
            // No packageNames filter: window changes from other apps are needed
            // to know when the user leaves a chosen app (only the package
            // name is used). Scrolls are only counted for chosen apps.
            packageNames = null
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val e = event ?: return
        val pkg = e.packageName?.toString() ?: return
        when (e.eventType) {
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED -> onWindowChanged(pkg)
            AccessibilityEvent.TYPE_VIEW_SCROLLED -> onScrolled(pkg)
        }
    }

    private fun onWindowChanged(pkg: String) {
        // The "time is over" screen is ours; its own window events must not dismiss it.
        if (overlay.isShowing && pkg == packageName) return

        // Over-limit app came to the front: show the message immediately.
        LimitOverlay.blocked[pkg]?.let {
            main.removeCallbacks(hideRunnable)
            foreground = if (pkg in config.packages) pkg else null
            overlay.show(it)
            if (foreground != null) refreshBubble(animate = false)
            return
        }
        // Any other app: the message no longer applies.
        if (overlay.isShowing && pkg !in PASS_THROUGH && pkg != currentKeyboard()) overlay.hide()

        if (pkg in config.packages) {
            main.removeCallbacks(hideRunnable)
            foreground = pkg
            refreshBubble(animate = false)
            evaluateReelLimit(pkg)
            return
        }
        if (pkg in PASS_THROUGH || pkg == currentKeyboard()) return
        // A popup, share sheet or dialog from another package is not "leaving the app".
        // Wait a moment and check where the user really is before hiding the brain.
        main.removeCallbacks(hideRunnable)
        main.postDelayed(hideRunnable, HIDE_DELAY_MS)
    }

    /** Runs shortly after a window from another package appeared. */
    private fun confirmLeft() {
        val fg = foreground
        if (fg != null && stillInFront(fg)) {
            refreshBubble(animate = false) // make sure it is visible
            return
        }
        foreground = null
        bubble.hide()
    }

    /** True if Android's usage events say [pkg] is still the app in front. */
    private fun stillInFront(pkg: String): Boolean {
        if (!UsageReader.hasUsageAccess(this)) return false
        return try {
            val now = System.currentTimeMillis()
            UsageReader.foregroundBetween(this, now - 15_000L, now, pkg) == pkg
        } catch (e: Exception) {
            false
        }
    }

    private fun onScrolled(pkg: String) {
        if (pkg !in config.packages) return
        // A scroll means the app is in front, even if a window change was missed.
        main.removeCallbacks(hideRunnable)
        foreground = pkg
        val now = System.currentTimeMillis()
        val last = lastScrollAt[pkg] ?: 0L
        lastScrollAt[pkg] = now
        if (now - last < BURST_GAP_MS) {
            // Same swipe, but bring the brain back if something hid it.
            if (!bubble.isShowing) refreshBubble(animate = false)
            return
        }
        store.increment(pkg)
        refreshBubble(animate = true)
        if (!evaluateReelLimit(pkg)) maybeNudge()
    }

    /** Scrolls today after energy restored by completed tasks. */
    private fun effectiveScrolls(): Int {
        val tasks = if (config.tasksDay == ScrollStore.today()) config.tasksToday else 0
        return (store.totalToday() - tasks * config.recoveryPerTask).coerceAtLeast(0)
    }

    /**
     * Shows or hides the full-screen message for the scroll limit or a
     * schedule. Returns true if the message is showing.
     */
    private fun evaluateReelLimit(pkg: String): Boolean {
        val reelKinds = setOf(LimitOverlay.Kind.REEL_LIMIT, LimitOverlay.Kind.SCHEDULE)
        val blockedByApp = LimitOverlay.blocked.containsKey(pkg)
        val info = if (blockedByApp || pkg !in config.packages) null else reelBlock(pkg)
        if (info != null) {
            overlay.show(info)
            return true
        }
        // No longer over the limit (a task was done, a schedule ended, settings changed).
        if (overlay.current?.kind in reelKinds) overlay.hide()
        return false
    }

    private fun reelBlock(pkg: String): LimitOverlay.Info? {
        val cal = Calendar.getInstance()
        val limit = config.effectiveLimit(cal)
        if (limit < 0) return null
        val open = Intent(this, MainActivity::class.java).addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        )
        if (limit == 0) {
            val s = config.activeSchedule(cal) ?: return null
            return LimitOverlay.Info(
                pkg, s.name, 0, 0, open,
                kind = LimitOverlay.Kind.SCHEDULE,
                title = "${s.name} is on",
                message = "Scrolling is paused until " +
                    "%02d:%02d".format(s.endMinute / 60, s.endMinute % 60) +
                    ". Take a break, and come back after.",
                secondaryLabel = null
            )
        }
        val effective = effectiveScrolls()
        if (effective < limit) return null
        val s = config.activeSchedule(cal)
        val why = if (s != null && s.reelLimit == limit) "${s.name} limit" else "daily limit"
        return LimitOverlay.Info(
            pkg, "", 0, 0, open,
            kind = LimitOverlay.Kind.REEL_LIMIT,
            title = "Reel limit reached",
            message = "You've scrolled ${store.totalToday()} times today, past your $why of " +
                "$limit. Take a break, or complete a task in Mindly to earn some energy back.",
            secondaryLabel = "Open Mindly"
        )
    }

    /** A short message from the brain every few scrolls, or when the limit is near. */
    private fun maybeNudge() {
        if (!config.bubble || !bubble.isShowing) return
        val total = store.totalToday()
        val effective = effectiveScrolls()
        val limit = config.effectiveLimit(Calendar.getInstance())
        if (limit >= 10 && effective == (limit * 8) / 10) {
            bubble.nudge("${limit - effective} scrolls left before your limit")
            return
        }
        val every = config.nudgeEvery
        if (every <= 0 || total == 0 || total % every != 0) return
        bubble.nudge(
            when (moodFor(total)) {
                BubbleMood.FRESH -> "$total scrolls today. Nice and light!"
                BubbleMood.NORMAL -> "$total scrolls so far. Stretch your thumbs?"
                BubbleMood.TIRED -> "$total scrolls. Your brain is getting tired."
                BubbleMood.EXHAUSTED -> "$total scrolls! Time to put the phone down."
            }
        )
    }

    /** Called by GuardService (any thread) when an app is over its limit. */
    fun showLimitOverlay(info: LimitOverlay.Info) {
        main.post { if (::overlay.isInitialized) overlay.show(info) }
    }

    /** Called by GuardService (any thread) when the message no longer applies. */
    fun hideLimitOverlay() {
        main.post {
            // Only the app-limit message belongs to the guard; scroll-limit and
            // schedule messages are managed here.
            if (::overlay.isInitialized && overlay.current?.kind == LimitOverlay.Kind.APP_LIMIT) overlay.hide()
        }
    }

    private fun refreshBubble(animate: Boolean) {
        if (!config.bubble || foreground == null) {
            bubble.hide()
            return
        }
        val count = store.totalToday()
        val mood = moodFor(count)
        if (bubble.isShowing) bubble.update(count, mood, animate) else bubble.show(count, mood)
    }

    /** Same rules as Flutter's BrainMoodLogic, including task recovery. */
    private fun moodFor(scrolls: Int): BubbleMood {
        val tasks = if (config.tasksDay == ScrollStore.today()) config.tasksToday else 0
        val effective = (scrolls - tasks * config.recoveryPerTask).coerceAtLeast(0)
        return when {
            effective <= config.freshMax -> BubbleMood.FRESH
            effective <= config.normalMax -> BubbleMood.NORMAL
            effective <= config.tiredMax -> BubbleMood.TIRED
            else -> BubbleMood.EXHAUSTED
        }
    }

    private fun currentKeyboard(): String? {
        val id = Settings.Secure.getString(contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)
        return id?.substringBefore('/')
    }

    /** Flutter changed the config (apps, bubble switch, tasks done). */
    override fun onSharedPreferenceChanged(p: SharedPreferences?, key: String?) {
        if (key != null && key != "config") return
        config = store.config()
        if (foreground != null && foreground !in config.packages) foreground = null
        refreshBubble(animate = false)
        foreground?.let { evaluateReelLimit(it) }
        if (foreground == null && overlay.current?.kind != LimitOverlay.Kind.APP_LIMIT) overlay.hide()
    }

    override fun onInterrupt() = Unit

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        instance = null
        main.removeCallbacksAndMessages(null)
        if (::overlay.isInitialized) overlay.hide()
        if (::prefs.isInitialized) prefs.unregisterOnSharedPreferenceChangeListener(this)
        if (::bubble.isInitialized) bubble.hide()
        return super.onUnbind(intent)
    }
}
