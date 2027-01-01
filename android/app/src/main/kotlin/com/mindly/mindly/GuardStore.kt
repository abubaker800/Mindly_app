package com.mindly.mindly

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** One monitored app as the background service sees it. */
data class GuardApp(val packageName: String, val name: String, val limitMinutes: Int)

/**
 * Limit-guard configuration pushed from Flutter (`syncConfig`).
 *
 * The service runs without Flutter, so everything it needs is stored here.
 */
data class GuardConfig(
    val enabled: Boolean,
    /** Minutes before the limit at which to warn, largest first, e.g. [5, 2]. */
    val warningMinutes: List<Int>,
    val apps: List<GuardApp>,
    val emergencyMinutes: Int,
    val emergencyPerDay: Int
) {
    companion object {
        val EMPTY = GuardConfig(false, emptyList(), emptyList(), 5, 3)

        fun fromJson(raw: String?): GuardConfig {
            if (raw.isNullOrBlank()) return EMPTY
            return try {
                val o = JSONObject(raw)

                val warnings = ArrayList<Int>()
                val w = o.optJSONArray("warnings") ?: JSONArray()
                for (i in 0 until w.length()) {
                    val v = w.optInt(i, 0)
                    if (v > 0 && !warnings.contains(v)) warnings.add(v)
                }

                val apps = ArrayList<GuardApp>()
                val a = o.optJSONArray("apps") ?: JSONArray()
                for (i in 0 until a.length()) {
                    val item = a.optJSONObject(i) ?: continue
                    val pkg = item.optString("p", "")
                    if (pkg.isEmpty()) continue
                    apps.add(
                        GuardApp(
                            pkg,
                            item.optString("n", pkg),
                            item.optInt("l", 30).coerceAtLeast(1)
                        )
                    )
                }

                GuardConfig(
                    enabled = o.optBoolean("enabled", false),
                    warningMinutes = warnings.sortedDescending(),
                    apps = apps,
                    emergencyMinutes = o.optInt("emergencyMinutes", 5).coerceIn(1, 60),
                    emergencyPerDay = o.optInt("emergencyPerDay", 3).coerceIn(0, 20)
                )
            } catch (e: Exception) {
                EMPTY
            }
        }
    }
}

/**
 * Small persistent store (Android SharedPreferences, separate from Flutter's)
 * for the guard config, temporary-access grants and per-day bookkeeping.
 */
class GuardStore(context: Context) {

    private val prefs = context.applicationContext
        .getSharedPreferences("mindly_guard", Context.MODE_PRIVATE)

    companion object {
        private const val K_CONFIG = "config"
        private const val P_GRANT = "grant:"
        private const val P_SENT = "sent:"
        private const val P_EMERGENCY = "emergency:"

        /** Local calendar date, used so daily bookkeeping resets at midnight. */
        fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
    }

    var configJson: String?
        get() = prefs.getString(K_CONFIG, null)
        set(value) {
            prefs.edit().putString(K_CONFIG, value).apply()
        }

    fun config(): GuardConfig = GuardConfig.fromJson(configJson)

    // ---- Temporary access ------------------------------------------------

    fun grantExpiry(pkg: String): Long = prefs.getLong(P_GRANT + pkg, 0L)

    fun setGrant(pkg: String, expiresAt: Long) {
        prefs.edit().putLong(P_GRANT + pkg, expiresAt).apply()
    }

    /** Packages with temporary access that has not expired yet. */
    fun activeGrants(now: Long): Map<String, Long> {
        val out = HashMap<String, Long>()
        for ((key, value) in prefs.all) {
            if (!key.startsWith(P_GRANT)) continue
            val expiry = value as? Long ?: continue
            if (expiry > now) out[key.removePrefix(P_GRANT)] = expiry
        }
        return out
    }

    // ---- Emergency access ------------------------------------------------

    fun emergencyUsedToday(): Int = prefs.getInt(P_EMERGENCY + today(), 0)

    fun incrementEmergency() {
        val key = P_EMERGENCY + today()
        prefs.edit().putInt(key, prefs.getInt(key, 0) + 1).apply()
    }

    // ---- Once-per-day notifications ----------------------------------------

    fun wasSent(key: String): Boolean = prefs.getBoolean(P_SENT + today() + ":" + key, false)

    fun markSent(key: String) {
        prefs.edit().putBoolean(P_SENT + today() + ":" + key, true).apply()
    }

    /** Removes bookkeeping from earlier days and expired grants. */
    fun cleanup(now: Long) {
        val today = today()
        val editor = prefs.edit()
        for ((key, value) in prefs.all) {
            val stale = when {
                key.startsWith(P_SENT) -> !key.startsWith(P_SENT + today)
                key.startsWith(P_EMERGENCY) -> key != P_EMERGENCY + today
                key.startsWith(P_GRANT) -> ((value as? Long) ?: 0L) <= now
                else -> false
            }
            if (stale) editor.remove(key)
        }
        editor.apply()
    }
}
