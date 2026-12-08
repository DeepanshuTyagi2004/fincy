package com.fincy.fincy.scan

import android.app.PendingIntent
import android.content.Intent

/** What the home-screen widget's tap starts, without Android objects so it can be tested. */
data class ScanWidgetLaunch(
    val componentClass: String,
    val extra: String,
    val intentFlags: Int,
    val pendingFlags: Int,
) {
    companion object {
        /**
         * An explicit MainActivity intent carrying the tile's scan marker, wrapped
         * in an immutable PendingIntent (no other app can change what it starts).
         */
        fun create() = ScanWidgetLaunch(
            componentClass = TileLaunch.MAIN_ACTIVITY,
            extra = ScanLaunch.EXTRA,
            intentFlags = Intent.FLAG_ACTIVITY_NEW_TASK,
            pendingFlags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
