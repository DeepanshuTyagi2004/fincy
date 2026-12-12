package com.fincy.fincy

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build

/**
 * Process entry. Holds no state of its own: background reading starts through WorkManager
 * and the receiver, and [com.fincy.fincy.background.EngineHub] is a lazy singleton. It makes
 * the `splits` channel the split pushes arrive on (the server names it), apart from the
 * payment alerts' own channel.
 */
class FincyApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(SPLITS_CHANNEL_ID, getString(R.string.splits_channel_name), NotificationManager.IMPORTANCE_DEFAULT),
        )
    }

    companion object {
        const val SPLITS_CHANNEL_ID = "splits"
    }
}
