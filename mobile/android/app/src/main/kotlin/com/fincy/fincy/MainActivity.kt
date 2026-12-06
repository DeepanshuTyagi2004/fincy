package com.fincy.fincy

import com.fincy.fincy.contract.ContractHost
import com.fincy.fincy.contract.FincyHostApi
import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.inbox.ContentResolverInboxSource
import com.fincy.fincy.inbox.InboxReader
import com.fincy.fincy.permission.SmsPermissions
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// A FragmentActivity: local_auth and the Truecaller SDK need one.
class MainActivity : FlutterFragmentActivity() {
    private val permissions = SmsPermissions(this)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val gate = IngestGate()
        val reader = InboxReader(ContentResolverInboxSource(contentResolver), gate)
        FincyHostApi.setUp(
            flutterEngine.dartExecutor.binaryMessenger,
            ContractHost(gate, reader, permissions),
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
