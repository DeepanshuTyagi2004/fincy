package com.fincy.fincy.popup

import android.content.Context
import android.content.Intent
import com.fincy.fincy.MainActivity
import com.fincy.fincy.alerts.AlertActions
import com.fincy.fincy.background.EngineHub
import com.fincy.fincy.background.LeaseOwnerSlot
import com.fincy.fincy.contract.ContractWiring
import com.fincy.fincy.scan.LaunchRouteStore
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The Split or Change popup of a payment notification: a translucent activity over whatever the
 * user is doing, with its own Flutter engine (spawned from the shared group, so it starts fast)
 * running `fincyPopupMain` with `[txnId, action]`. It is a FragmentActivity because the app
 * lock's device unlock (local_auth) needs one.
 *
 * It never reads messages, so its lease owner never takes the ingest lease. Dart closes it
 * through the host's `closePopup`, and asks it to open the app (the paywall) through a small
 * channel of its own. A request that does not parse still starts the engine, with no arguments:
 * Dart rejects those and closes (the activity is not exported, so this does not happen).
 */
class PopupActivity : FlutterFragmentActivity() {
    private val leaseOwner = LeaseOwnerSlot()
    private var engine: FlutterEngine? = null

    // Fully transparent: the popup draws its own scrim.
    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        engine?.let { return it }
        val request = PopupRequest.from(
            intent.getLongExtra(AlertActions.EXTRA_TXN_ID, -1L),
            intent.getStringExtra(AlertActions.EXTRA_ACTION),
        )
        val spawned = EngineHub.spawnPopup(this, request?.entrypointArgs() ?: emptyList())
        try {
            ContractWiring.attach(
                this,
                spawned,
                leaseOwner = leaseOwner.replace(),
                onClosePopup = { finish() },
            )
            MethodChannel(spawned.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
                if (call.method == "openApp") {
                    openApp(call.arguments as? String)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        } catch (e: Throwable) {
            leaseOwner.release()
            spawned.destroy()
            throw e
        }
        engine = spawned
        return spawned
    }

    // The engine is the activity's own, not the framework's: destroyed here, after the fragment
    // let go of it.
    override fun onDestroy() {
        super.onDestroy()
        leaseOwner.release()
        engine?.destroy()
        engine = null
    }

    /** Opens the app (at [route] when it is one the app accepts), then closes the popup. */
    private fun openApp(route: String?) {
        val intent = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        if (route != null && LaunchRouteStore.accepts(route)) {
            intent.putExtra(LaunchRouteStore.ROUTE_EXTRA, route)
        }
        startActivity(intent)
        finish()
    }

    private companion object {
        const val CHANNEL = "com.fincy.fincy/popup"
    }
}
