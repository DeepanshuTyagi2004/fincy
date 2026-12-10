package com.fincy.fincy.permission

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager

/** [SmsPermissionPort] for an engine with no activity: reports the state, never prompts. */
class HeadlessSmsPermissions(private val context: Context) : SmsPermissionPort {
    override fun state(): PermissionState =
        if (context.checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED) {
            PermissionState.GRANTED
        } else {
            PermissionState.DENIED
        }

    override fun request(done: (PermissionState) -> Unit) = done(state())

    override fun requestReceiveSms(done: (Boolean) -> Unit) =
        done(context.checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED)

    override fun openAppSettings() {}
}
