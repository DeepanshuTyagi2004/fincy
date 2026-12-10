package com.fincy.fincy.permission

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings

/** What the contract needs from the SMS permission; the activity implements it. */
interface SmsPermissionPort {
    fun state(): PermissionState

    /** Asks the system. [done] runs once, on the main thread, with the outcome. */
    fun request(done: (PermissionState) -> Unit)

    /** Asks for RECEIVE_SMS alone. [done] runs once, on the main thread, with whether it is granted. */
    fun requestReceiveSms(done: (Boolean) -> Unit)

    fun openAppSettings()
}

/**
 * [SmsPermissionPort] over an [Activity]. FlutterActivity is a plain
 * `android.app.Activity`, so the result arrives in `onRequestPermissionsResult`
 * (forward it to [onResult]). Only a boolean "asked before" is persisted.
 */
class SmsPermissions(private val activity: Activity) : SmsPermissionPort {
    private var pending: ((PermissionState) -> Unit)? = null
    private var pendingReceive: ((Boolean) -> Unit)? = null

    private val prefs get() = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    override fun state(): PermissionState = SmsPermissionResolver.resolve(
        granted = activity.checkSelfPermission(PERMISSION) == PackageManager.PERMISSION_GRANTED,
        askedBefore = prefs.getBoolean(ASKED, false),
        showRationale = activity.shouldShowRequestPermissionRationale(PERMISSION),
    )

    override fun request(done: (PermissionState) -> Unit) {
        val current = state()
        // Granted already, or the system will not prompt: answer without asking.
        if (current != PermissionState.DENIED || pending != null) {
            done(current)
            return
        }
        pending = done
        prefs.edit().putBoolean(ASKED, true).apply()
        // Both together: RECEIVE_SMS wakes the background read, READ_SMS reads the inbox.
        activity.requestPermissions(arrayOf(PERMISSION, Manifest.permission.RECEIVE_SMS), REQUEST_CODE)
    }

    private fun receiveGranted() =
        activity.checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED

    override fun requestReceiveSms(done: (Boolean) -> Unit) {
        if (receiveGranted() || pendingReceive != null) {
            done(receiveGranted())
            return
        }
        pendingReceive = done
        activity.requestPermissions(arrayOf(Manifest.permission.RECEIVE_SMS), RECEIVE_REQUEST_CODE)
    }

    /** Call from `Activity.onRequestPermissionsResult`. */
    fun onResult(requestCode: Int) {
        if (requestCode == RECEIVE_REQUEST_CODE) {
            val done = pendingReceive ?: return
            pendingReceive = null
            done(receiveGranted())
            return
        }
        if (requestCode != REQUEST_CODE) return
        val done = pending ?: return
        pending = null
        done(state())
    }

    override fun openAppSettings() {
        activity.startActivity(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${activity.packageName}"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    private companion object {
        const val PERMISSION = Manifest.permission.READ_SMS
        const val PREFS = "fincy_permissions"
        const val ASKED = "sms_asked"
        const val REQUEST_CODE = 4101
        const val RECEIVE_REQUEST_CODE = 4102
    }
}
