package com.edufyi.hr_gps_companion

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Restores shift GPS tracking after device reboot or app update when allowed by Android OS,
 * or surfaces a safe high-priority recovery prompt when Android 15+ / OEM rules defer background starts.
 */
class TrackingBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val supported = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON"
        )
        if (!supported.contains(action)) {
            return
        }

        val state = ForegroundLocationService.readPersistedResumeConfig(context) ?: return
        val canStartForegroundLocationOnBoot =
            Build.VERSION.SDK_INT < 35 &&
                ForegroundLocationService.hasAnyLocationPermission(context) &&
                ForegroundLocationService.hasBackgroundPermission(context)

        if (canStartForegroundLocationOnBoot) {
            try {
                ForegroundLocationService.startService(
                    context = context,
                    employeeId = state.first,
                    intervalSeconds = state.second,
                    accuracyThresholdMeters = state.third
                )
                return
            } catch (_: Throwable) {
                // Fall through cleanly to user-facing resume notification on strict OEM ROMs.
            }
        }

        ForegroundLocationService.markInterruptedAfterReboot(
            context = context,
            employeeId = state.first
        )
    }
}
