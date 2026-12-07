package com.fincy.fincy.scan

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri

/** Real [UpiLauncher]. Needs the `upi` `<queries>` entry (Android 11+). */
class AndroidUpiLauncher(private val context: Context) : UpiLauncher {
    private fun viewIntent(uri: String) = Intent(Intent.ACTION_VIEW, Uri.parse(uri))

    override fun resolve(uri: String): UpiResolution {
        val info = context.packageManager
            .resolveActivity(viewIntent(uri), PackageManager.MATCH_DEFAULT_ONLY)
            ?.activityInfo ?: return UpiResolution.NONE
        // With no default, resolveActivity returns the system ResolverActivity.
        return if (info.packageName == "android") UpiResolution.SYSTEM_RESOLVER else UpiResolution.APP
    }

    override fun start(uri: String, chooser: Boolean) {
        val intent = viewIntent(uri)
        val launch = if (chooser) Intent.createChooser(intent, null) else intent
        context.startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }
}
