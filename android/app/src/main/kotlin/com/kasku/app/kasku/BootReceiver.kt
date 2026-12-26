package com.kasku.app.kasku

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Memasang lagi pengingat harian setelah HP restart atau aplikasi diperbarui. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            DailyReminderReceiver.restore(context)
        }
    }
}
