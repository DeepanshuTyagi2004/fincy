package com.fincy.fincy

import com.fincy.fincy.background.EngineHub
import com.fincy.fincy.background.LeaseOwnerSlot
import com.fincy.fincy.contract.ContractWiring
import com.fincy.fincy.permission.SmsPermissions
import com.fincy.fincy.scan.LaunchRouteStore
import com.fincy.fincy.scan.ScanLaunch
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import com.fincy.fincy.contract.FincyEventsApi
import com.fincy.fincy.live.Debounce
import com.fincy.fincy.live.HandlerScheduler
import com.fincy.fincy.live.InboxWatcher
import com.fincy.fincy.live.LiveSignals
import com.fincy.fincy.live.LiveSink
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper

// A FragmentActivity: local_auth and the Truecaller SDK need one.
class MainActivity : FlutterFragmentActivity() {
    private val permissions = SmsPermissions(this)
    private val launchRoute = LaunchRouteStore()
    private val leaseOwner = LeaseOwnerSlot()
    private var watcher: InboxWatcher? = null
    private var sink: LiveSink? = null

    // Main thread only. A signal posted just before onPause is dropped.
    private var live = false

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
            intent?.getStringExtra(LaunchRouteStore.ROUTE_EXTRA),
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // A second engine setup replaces the watcher and sink: release the old ones.
        sink?.let { LiveSignals.detach(it) }
        watcher?.unregister()
        ContractWiring.attach(
            this,
            flutterEngine,
            permissions,
            launchRoute,
            leaseOwner.replace(),
            onHideInRecents = ::hideInRecents,
        )
        EngineHub.registerApp(flutterEngine)
        val events = FincyEventsApi(flutterEngine.dartExecutor.binaryMessenger)
        val main = Handler(Looper.getMainLooper())
        // FlutterApi calls must run on the platform thread; the listener
        // service signals from elsewhere, so every signal is posted. Replies
        // are ignored: a signal is a hint, the next catch-up covers a miss.
        sink = object : LiveSink {
            override fun inboxChanged() {
                main.post { if (live) events.inboxChanged {} }
            }

            override fun notificationQueued() {
                main.post { if (live) events.notificationQueued {} }
            }
        }
        watcher = InboxWatcher(
            contentResolver,
            main,
            Debounce(HandlerScheduler(main), INBOX_DEBOUNCE_MS) { LiveSignals.inboxChanged() },
        )
    }

    // Only from Android 13. Below it the one switch is FLAG_SECURE, which also
    // blocks the user's own screenshots, so it is not used.
    private fun hideInRecents(hide: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!hide)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        EngineHub.unregisterApp(flutterEngine)
        leaseOwner.release()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    // Live only while the app is in the foreground: no receiver, no background work.
    override fun onResume() {
        super.onResume()
        live = true
        watcher?.register()
        sink?.let { LiveSignals.attach(it) }
    }

    override fun onPause() {
        live = false
        sink?.let { LiveSignals.detach(it) }
        watcher?.unregister()
        super.onPause()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        this.permissions.onResult(requestCode, answered = grantResults.isNotEmpty())
    }

    private companion object {
        const val INBOX_DEBOUNCE_MS = 400L
    }
}
