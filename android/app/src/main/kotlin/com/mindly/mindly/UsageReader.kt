package com.mindly.mindly

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Build
import android.os.Process
import java.util.Calendar

/**
 * Reads app usage from Android's UsageStatsManager.
 *
 * Shared by the Flutter bridge (MindlyNative) and the background
 * GuardService so both always compute usage the same way.
 */
object UsageReader {

    // UsageEvents.Event types. Numeric values are stable across API levels.
    private const val EVENT_RESUMED = 1          // MOVE_TO_FOREGROUND / ACTIVITY_RESUMED
    private const val EVENT_PAUSED = 2           // MOVE_TO_BACKGROUND / ACTIVITY_PAUSED
    private const val EVENT_SCREEN_OFF = 16      // SCREEN_NON_INTERACTIVE (API 28+)
    private const val EVENT_DEVICE_SHUTDOWN = 26 // DEVICE_SHUTDOWN

    fun hasUsageAccess(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        return checkUsageOp(context, appOps) == AppOpsManager.MODE_ALLOWED
    }

    @Suppress("DEPRECATION")
    private fun checkUsageOp(context: Context, appOps: AppOpsManager): Int {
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

    /** Local midnight today, in epoch milliseconds. */
    fun startOfToday(): Long {
        val cal = Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY, 0)
        cal.set(Calendar.MINUTE, 0)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        return cal.timeInMillis
    }

    /**
     * Foreground milliseconds per package since local midnight.
     *
     * An app is "in use" while at least one of its activities is resumed.
     * Sessions are closed when the screen turns off or the device shuts down,
     * and any app still in the foreground is counted up to now. Android may
     * not report every event, so this is an accurate estimate, not a stopwatch.
     */
    fun usageToday(context: Context, packages: Collection<String>): Map<String, Long> =
        usageBetween(context, packages, startOfToday(), System.currentTimeMillis())

    /**
     * Phase 6: foreground milliseconds per package for each of the last [days]
     * local days, today first. Android keeps usage events for a limited time
     * (often about a week), so older days may come back empty.
     */
    fun usageHistory(context: Context, packages: Collection<String>, days: Int): List<Pair<Long, Map<String, Long>>> {
        val now = System.currentTimeMillis()
        val out = ArrayList<Pair<Long, Map<String, Long>>>()
        val cal = Calendar.getInstance()
        cal.timeInMillis = startOfToday()
        var end = now
        for (i in 0 until days) {
            val start = cal.timeInMillis
            out.add(start to usageBetween(context, packages, start, end))
            end = start
            // Calendar handles daylight-saving days correctly.
            cal.add(Calendar.DAY_OF_MONTH, -1)
        }
        return out
    }

    /** Foreground milliseconds per package between [from] and [to]. */
    fun usageBetween(context: Context, packages: Collection<String>, from: Long, to: Long): Map<String, Long> {
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = to
        val dayStart = from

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
        if (events != null) {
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
        }

        // Apps still in the foreground right now.
        for (pkg in resumed.keys.toList()) {
            if (resumed[pkg]?.isNotEmpty() == true) closeSession(pkg, now)
        }

        val result = HashMap<String, Long>()
        for (pkg in wanted) result[pkg] = totals[pkg] ?: 0L
        return result
    }

    /**
     * Walks usage events between [from] and [to] and returns the package that
     * is in the foreground at [to]. Starts from [previous] (the answer of the
     * last call) so a short window is enough between checks.
     */
    fun foregroundBetween(context: Context, from: Long, to: Long, previous: String?): String? {
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val events = usm.queryEvents(from, to) ?: return previous
        val event = UsageEvents.Event()
        var foreground = previous
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            when (event.eventType) {
                EVENT_RESUMED -> foreground = event.packageName
                EVENT_SCREEN_OFF, EVENT_DEVICE_SHUTDOWN -> foreground = null
            }
        }
        return foreground
    }
}
