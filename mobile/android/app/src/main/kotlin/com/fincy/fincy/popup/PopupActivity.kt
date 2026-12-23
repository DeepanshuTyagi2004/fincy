package com.fincy.fincy.popup

import android.content.Context
import android.content.Intent
import android.os.Bundle
import com.fincy.fincy.MainActivity
import com.fincy.fincy.alerts.AlertActions
import com.fincy.fincy.background.EngineHub
import com.fincy.fincy.background.LeaseOwnerSlot
import com.fincy.fincy.contract.ContractWiring
import com.fincy.fincy.scan.LaunchRouteStore
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngine.EngineLifecycleListener

/**
 * The Split or Change popup of a payment notification: a translucent activity over whatever the
 * user is doing, with its own Flutter engine (spawned from the shared group, so it starts fast)
 * running `fincyPopupMain` with `[txnId, action]` (plus the amount and payee for the header it draws before the ledger opens). It is a FragmentActivity because the app
 * lock's device unlock (local_auth) needs one.
 *
 * It never reads messages, so its lease owner never takes the ingest lease. Dart closes it
 * through the host's `closePopup`, and asks it to open the app (the paywall) through `openAppAt`. A request that does not parse still starts the engine, with no arguments:
 * Dart rejects those and closes (the activity is not exported, so this does not happen).
 */
class PopupActivity : FlutterFragmentActivity() {
    private val leaseOwner = LeaseOwnerSlot()
    private var engine: FlutterEngine? = null
    private val destroyOnce = DestroyOnce()
    private val leave = PopupLeave()

    // Fully transparent: the popup draws its own scrim.
    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        engine?.let { return it }
        val request = PopupRequest.from(
            intent.getLongExtra(AlertActions.EXTRA_TXN_ID, -1L),
            intent.getStringExtra(AlertActions.EXTRA_ACTION),
            intent.getLongExtra(AlertActions.EXTRA_PAISE, 0L),
            intent.getStringExtra(AlertActions.EXTRA_PAYEE),
        )
        val spawned = EngineHub.spawnPopup(this, request?.entrypointArgs() ?: emptyList())
        try {
            ContractWiring.attach(
                this,
                spawned,
                leaseOwner = leaseOwner.replace(),
                onClosePopup = { finish() },
                onOpenApp = { openApp(it) },
            )
        } catch (e: Throwable) {
            leaseOwner.release()
            spawned.destroy()
            throw e
        }
        // The fragment destroys this engine itself with the host; hear it so we never do it twice.
        val once = destroyOnce
        spawned.addEngineLifecycleListener(object : EngineLifecycleListener {
            override fun onPreEngineRestart() = Unit

            override fun onEngineWillDestroy() = once.markDestroyed()
        })
        engine = spawned
        return spawned
    }

    // Every start passes here, the plugins' pickers included.
    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        super.startActivityForResult(intent, requestCode, options)
        leave.started(requestCode) // after: a start that throws is not awaited
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        leave.returned()
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onStop() {
        super.onStop()
        if (leave.closeOnStop(isChangingConfigurations)) finish()
    }

    // The engine is the activity's own, but the fragment destroys it too (see [DestroyOnce]): here
    // only when it has not.
    override fun onDestroy() {
        super.onDestroy()
        leaseOwner.release()
        engine?.let { e -> destroyOnce.destroyUnlessDone { e.destroy() } }
        engine = null
    }

    /** Opens the app (at [route] when it is one the app accepts), then closes the popup. */
    private fun openApp(route: String) {
        val intent = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        if (LaunchRouteStore.accepts(route)) {
            intent.putExtra(LaunchRouteStore.ROUTE_EXTRA, route)
        }
        startActivity(intent)
        finish()
    }
}
