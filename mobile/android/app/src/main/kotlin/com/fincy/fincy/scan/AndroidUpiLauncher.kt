package com.fincy.fincy.scan

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri

/** Real [UpiLauncher]. Needs the `upi` `<queries>` entry (Android 11+). */
class AndroidUpiLauncher(private val context: Context) : UpiLauncher {
    private fun viewIntent(uri: String) = Intent(Intent.ACTION_VIEW, Uri.parse(uri))

    /**
     * Lists the apps first: with several UPI apps and no default,
     * resolveActivity(MATCH_DEFAULT_ONLY) returns null on Android 16 (the
     * system ResolverActivity is not a default handler), which read as "no
     * UPI app" while a dozen were installed.
     */
    override fun resolve(uri: String): UpiResolution {
        val pm = context.packageManager
        val intent = viewIntent(uri)
        val apps = pm.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
        val default = pm.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY)?.activityInfo
        return UpiResolution.of(apps.size, default?.packageName)
    }

    // [context] is the Activity, so no NEW_TASK flag: the UPI app opens on top of Fincy.
    override fun start(uri: String, chooser: Boolean): Boolean {
        val intent = viewIntent(uri)
        return try {
            context.startActivity(if (chooser) Intent.createChooser(intent, null) else intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: SecurityException) {
            false
        }
    }
}
