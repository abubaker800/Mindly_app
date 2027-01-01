package com.mindly.mindly

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/** A time window with its own reel limit (0 = no scrolling). Mirrors Dart's ReelSchedule. */
data class ScrollSchedule(
    val name: String,
    val days: Set<Int>, // 1 = Monday ... 7 = Sunday
    val startMinute: Int,
    val endMinute: Int,
    val reelLimit: Int
) {
    fun isActiveAt(cal: Calendar): Boolean {
        if (days.isEmpty()) return false
        val minute = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val today = (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
        val yesterday = if (today == 1) 7 else today - 1
        return when {
            startMinute < endMinute -> today in days && minute >= startMinute && minute < endMinute
            startMinute == endMinute -> today in days
            else -> (today in days && minute >= startMinute) || (yesterday in days && minute < endMinute)
        }
    }
}

/**
 * Scroll counter settings pushed from Flutter. The accessibility service runs
 * without Flutter, so everything it needs is stored natively.
 */
data class ScrollConfig(
    /** Apps whose scrolls are counted (the user's "reels apps"). */
    val packages: Set<String>,
    /** Show the floating brain while one of [packages] is open. */
    val bubble: Boolean,
    /** Tasks completed on [tasksDay]; each restores [recoveryPerTask] scrolls of energy. */
    val tasksToday: Int,
    val tasksDay: String,
    val recoveryPerTask: Int,
    val freshMax: Int,
    val normalMax: Int,
    val tiredMax: Int,
    /** Full-screen message after this many scrolls a day (0 = off). */
    val reelLimit: Int = 0,
    /** The brain shows a short message every this many scrolls (0 = off). */
    val nudgeEvery: Int = 0,
    val schedules: List<ScrollSchedule> = emptyList()
) {
    /** Schedule that is strictest right now, or null if none is active. */
    fun activeSchedule(cal: Calendar): ScrollSchedule? =
        schedules.filter { it.isActiveAt(cal) }.minByOrNull { it.reelLimit }

    /** Reel limit in force now: -1 = none, 0 = scrolling blocked. */
    fun effectiveLimit(cal: Calendar): Int {
        var best = if (reelLimit > 0) reelLimit else -1
        val s = activeSchedule(cal)
        if (s != null && (best < 0 || s.reelLimit < best)) best = s.reelLimit
        return best
    }

    companion object {
        val EMPTY = ScrollConfig(emptySet(), true, 0, "", 10, 10, 30, 50)

        private fun parseSchedules(a: JSONArray?): List<ScrollSchedule> {
            if (a == null) return emptyList()
            val out = ArrayList<ScrollSchedule>()
            for (i in 0 until a.length()) {
                val o = a.optJSONObject(i) ?: continue
                val d = o.optJSONArray("days") ?: continue
                val days = HashSet<Int>()
                for (j in 0 until d.length()) d.optInt(j, 0).takeIf { it in 1..7 }?.let { days.add(it) }
                out.add(
                    ScrollSchedule(
                        name = o.optString("name", "Schedule"),
                        days = days,
                        startMinute = o.optInt("start", 0),
                        endMinute = o.optInt("end", 0),
                        reelLimit = o.optInt("limit", 0).coerceAtLeast(0)
                    )
                )
            }
            return out
        }

        fun fromJson(raw: String?): ScrollConfig {
            if (raw.isNullOrBlank()) return EMPTY
            return try {
                val o = JSONObject(raw)
                val pk = HashSet<String>()
                val a = o.optJSONArray("packages") ?: JSONArray()
                for (i in 0 until a.length()) a.optString(i)?.takeIf { it.isNotEmpty() }?.let { pk.add(it) }
                ScrollConfig(
                    packages = pk,
                    bubble = o.optBoolean("bubble", true),
                    tasksToday = o.optInt("tasksToday", 0),
                    tasksDay = o.optString("tasksDay", ""),
                    recoveryPerTask = o.optInt("recoveryPerTask", 10),
                    freshMax = o.optInt("freshMax", 10),
                    normalMax = o.optInt("normalMax", 30),
                    tiredMax = o.optInt("tiredMax", 50),
                    reelLimit = o.optInt("reelLimit", 0),
                    nudgeEvery = o.optInt("nudgeEvery", 0),
                    schedules = parseSchedules(o.optJSONArray("schedules"))
                )
            } catch (e: Exception) {
                EMPTY
            }
        }
    }
}

/** Daily scroll counts per app, kept for [KEEP_DAYS] days. */
class ScrollStore(context: Context) {

    private val prefs = context.applicationContext
        .getSharedPreferences("mindly_scrolls", Context.MODE_PRIVATE)

    companion object {
        private const val K_CONFIG = "config"
        private const val P_COUNT = "c:" // c:<day>:<package>
        const val KEEP_DAYS = 31

        fun dayOf(millis: Long): String =
            SimpleDateFormat("yyyy-MM-dd", Locale.US).format(millis)

        fun today(): String = dayOf(System.currentTimeMillis())
    }

    var configJson: String?
        get() = prefs.getString(K_CONFIG, null)
        set(value) {
            prefs.edit().putString(K_CONFIG, value).apply()
        }

    fun config(): ScrollConfig = ScrollConfig.fromJson(configJson)

    fun increment(pkg: String) {
        val key = "$P_COUNT${today()}:$pkg"
        prefs.edit().putInt(key, prefs.getInt(key, 0) + 1).apply()
    }

    /** Scrolls per package on [day]. */
    fun countsFor(day: String): Map<String, Int> {
        val prefix = "$P_COUNT$day:"
        val out = HashMap<String, Int>()
        for ((key, value) in prefs.all) {
            if (key.startsWith(prefix) && value is Int) out[key.removePrefix(prefix)] = value
        }
        return out
    }

    fun totalToday(): Int = countsFor(today()).values.sum()

    /** The last [days] local days, today first: (midnight millis, counts). */
    fun history(days: Int): List<Pair<Long, Map<String, Int>>> {
        val cal = Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY, 0)
        cal.set(Calendar.MINUTE, 0)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        val out = ArrayList<Pair<Long, Map<String, Int>>>()
        for (i in 0 until days) {
            out.add(cal.timeInMillis to countsFor(dayOf(cal.timeInMillis)))
            cal.add(Calendar.DAY_OF_MONTH, -1)
        }
        return out
    }

    /** Drops counts older than [KEEP_DAYS]. */
    fun cleanup() {
        val cal = Calendar.getInstance()
        cal.add(Calendar.DAY_OF_MONTH, -KEEP_DAYS)
        val oldest = dayOf(cal.timeInMillis)
        val editor = prefs.edit()
        for (key in prefs.all.keys) {
            if (!key.startsWith(P_COUNT)) continue
            val day = key.removePrefix(P_COUNT).substringBefore(':')
            if (day < oldest) editor.remove(key)
        }
        editor.apply()
    }

    fun clear() {
        prefs.edit().clear().apply()
    }
}
