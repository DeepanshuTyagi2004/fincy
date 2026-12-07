package com.fincy.fincy.scan

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** The "Scan to pay" Quick Settings tile. */
class ScanTileService : TileService() {
    override fun onStartListening() {
        qsTile?.apply {
            state = Tile.STATE_ACTIVE
            label = getString(com.fincy.fincy.R.string.scan_tile_label)
            updateTile()
        }
    }

    override fun onClick() {
        val launch = TileLaunch.forSdk(Build.VERSION.SDK_INT)
        val intent = Intent()
            .setComponent(ComponentName(packageName, launch.componentClass))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            .putExtra(launch.extra, true)
        if (launch.usePendingIntent) {
            val pending = PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            startActivityAndCollapse(pending)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
