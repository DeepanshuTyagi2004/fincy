package com.fincy.fincy.background

import android.content.Context
import com.fincy.fincy.alerts.LeasePort
import com.fincy.fincy.contract.FincyEventsApi
import com.fincy.fincy.contract.ContractWiring
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineGroup
import io.flutter.embedding.engine.dart.DartExecutor
import kotlinx.coroutines.CompletableDeferred

/**
 * The process's Flutter engines. The live app engine registers here while the activity has
 * one; background reading uses it when present and otherwise spawns a headless engine that
 * runs [ENTRYPOINT]. Main thread only, except [newWaiter] and [readDone].
 */
object EngineHub {
    const val ENTRYPOINT = "fincyBackgroundMain"

    @Volatile
    var appEngine: FlutterEngine? = null
        private set

    private var group: FlutterEngineGroup? = null

    @Volatile
    private var waiter: CompletableDeferred<Unit>? = null

    fun registerApp(engine: FlutterEngine) {
        appEngine = engine
    }

    fun unregisterApp(engine: FlutterEngine) {
        if (appEngine === engine) appEngine = null
    }

    /** A fresh signal for the next `backgroundReadDone`. Create it before starting the read. */
    fun newWaiter(): CompletableDeferred<Unit> = CompletableDeferred<Unit>().also { waiter = it }

    /** Called from the `backgroundReadDone` host call. */
    fun readDone() {
        waiter?.complete(Unit)
    }

    /** Starts a headless engine on [ENTRYPOINT] with the host contract attached. Main thread. */
    fun spawnHeadless(context: Context): FlutterEngine {
        val app = context.applicationContext
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(app)
        loader.ensureInitializationComplete(app, null)
        val g = group ?: FlutterEngineGroup(app).also { group = it }
        val entry = DartExecutor.DartEntrypoint(loader.findAppBundlePath(), ENTRYPOINT)
        val engine = g.createAndRunEngine(app, entry)
        ContractWiring.attach(app, engine)
        return engine
    }

    /** Asks an engine to read new messages; completion arrives through [readDone]. Main thread. */
    fun requestRead(engine: FlutterEngine) {
        FincyEventsApi(engine.dartExecutor.binaryMessenger).readInBackground {}
    }

    /** Tells the live app engine the ledger changed somewhere else (popup, headless read). */
    fun ledgerChanged() {
        appEngine?.let { FincyEventsApi(it.dartExecutor.binaryMessenger).ledgerChanged {} }
    }
}

/** The real [LeasePort]: the lease is process-wide, so the signals go through [EngineHub]. */
class AndroidLeasePort : LeasePort {
    override fun acquire(timeoutMs: Long) = IngestLease.tryAcquire(timeoutMs)

    override fun release() = IngestLease.release()

    override fun backgroundReadDone() = EngineHub.readDone()

    override fun ledgerChangedElsewhere() = EngineHub.ledgerChanged()
}
