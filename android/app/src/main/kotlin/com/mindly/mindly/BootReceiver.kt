package com.mindly.mindly

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Restarts the limit guard after a reboot or an app update, but only if the
 * user had switched it on. Nothing starts if it was off.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED && action != Intent.ACTION_MY_PACKAGE_REPLACED) {
            return
        }
        val cfg = GuardStore(context).config()
        if (cfg.enabled && cfg.apps.isNotEmpty() && UsageReader.hasUsageAccess(context)) {
            try {
                GuardService.start(context)
            } catch (e: Exception) {
                // Will start again the next time Mindly is opened.
            }
        }
    }
}
