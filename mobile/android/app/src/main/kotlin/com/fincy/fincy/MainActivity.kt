package com.fincy.fincy

import com.fincy.fincy.contract.ContractHost
import com.fincy.fincy.contract.FincyHostApi
import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.inbox.ContentResolverInboxSource
import com.fincy.fincy.inbox.InboxReader
import com.fincy.fincy.notify.AndroidNotificationPort
import com.fincy.fincy.permission.SmsPermissions
import com.fincy.fincy.scan.AndroidUpiLauncher
import com.fincy.fincy.scan.LaunchRouteStore
import com.fincy.fincy.scan.ScanLaunch
import com.fincy.fincy.scan.UpiHandoff
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import android.content.Intent
import android.os.Bundle

// A FragmentActivity: local_auth and the Truecaller SDK need one.
class MainActivity : FlutterFragmentActivity() {
    private val permissions = SmsPermissions(this)
    private val launchRoute = LaunchRouteStore()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (ScanLaunch.captureOnCreate(savedInstanceState)) captureLaunch(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        captureLaunch(intent)
    }

    private fun captureLaunch(intent: Intent?) {
        launchRoute.capture(
            intent?.dataString,
            intent?.getBooleanExtra(ScanLaunch.EXTRA, false) == true,
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val gate = IngestGate()
        val reader = InboxReader(ContentResolverInboxSource(contentResolver), gate)
        FincyHostApi.setUp(
            flutterEngine.dartExecutor.binaryMessenger,
            ContractHost(gate, reader, permissions, UpiHandoff(AndroidUpiLauncher(this)), launchRoute, AndroidNotificationPort(this)),
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        this.permissions.onResult(requestCode)
    }
}
