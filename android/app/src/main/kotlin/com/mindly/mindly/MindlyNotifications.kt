package com.mindly.mindly

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build

/** Notification channels and builders for the limit guard. */
object MindlyNotifications {

    const val CHANNEL_GUARD = "mindly_guard"
    const val CHANNEL_ALERTS = "mindly_alerts"
    const val ONGOING_ID = 1001

    private const val BRAND_COLOR = 0xFF7866D8.toInt()

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val guard = NotificationChannel(
            CHANNEL_GUARD,
            "Limit monitoring",
            NotificationManager.IMPORTANCE_LOW
        )
        guard.description = "Shows that Mindly is checking your app limits."
        guard.setShowBadge(false)

        val alerts = NotificationChannel(
            CHANNEL_ALERTS,
            "Limit warnings",
            NotificationManager.IMPORTANCE_HIGH
        )
        alerts.description = "Warnings before and when an app's daily limit is reached."

        nm.createNotificationChannel(guard)
        nm.createNotificationChannel(alerts)
    }

    /** True if Mindly may show notifications (Android 13+ needs a runtime permission). */
    fun canPost(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (!granted) return false
        }
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) nm.areNotificationsEnabled() else true
    }

    @Suppress("DEPRECATION")
    private fun builder(context: Context, channel: String): Notification.Builder {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channel)
        } else {
            Notification.Builder(context)
        }
    }

    /** PendingIntent that opens Mindly, optionally with a restriction request. */
    fun openAppIntent(context: Context, requestCode: Int, intent: Intent?): PendingIntent {
        val target = intent ?: Intent(context, MainActivity::class.java).addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        )
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getActivity(context, requestCode, target, flags)
    }

    /** The always-visible notification required for a foreground service. */
    fun ongoing(context: Context, text: String): Notification {
        val b = builder(context, CHANNEL_GUARD)
            .setSmallIcon(R.drawable.ic_stat_mindly)
            .setColor(BRAND_COLOR)
            .setContentTitle("Mindly is watching your app limits")
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setContentIntent(openAppIntent(context, 0, null))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            b.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return b.build()
    }

    /** A heads-up warning. Silently skipped if notifications are not allowed. */
    @Suppress("DEPRECATION")
    fun alert(context: Context, id: Int, title: String, text: String, contentIntent: PendingIntent) {
        if (!canPost(context)) return
        val b = builder(context, CHANNEL_ALERTS)
            .setSmallIcon(R.drawable.ic_stat_mindly)
            .setColor(BRAND_COLOR)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            b.setCategory(Notification.CATEGORY_REMINDER)
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            b.setPriority(Notification.PRIORITY_HIGH)
            b.setDefaults(Notification.DEFAULT_ALL)
        }
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            nm.notify(id, b.build())
        } catch (e: SecurityException) {
            // Permission revoked between the check and the call; nothing to do.
        }
    }
}
