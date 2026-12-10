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
    const val POPUP_ENTRYPOINT = "fincyPopupMain"

    @Volatile
    var appEngine: FlutterEngine? = null
        private set

    private var group: FlutterEngineGroup? = null

    private val signal = ReadSignal()

    fun registerApp(engine: FlutterEngine) {
        appEngine = engine
    }

    fun unregisterApp(engine: FlutterEngine) {
        if (appEngine === engine) appEngine = null
    }

    /** A fresh signal for the next `backgroundReadDone`. Create it before starting the read. */
    fun newWaiter(): CompletableDeferred<Unit> = signal.arm()

    fun clearWaiter() = signal.disarm()

    /** Called from the `backgroundReadDone` host call. */
    fun readDone() = signal.done()

    /** Starts a headless engine on [ENTRYPOINT] with the host contract attached. Main thread. */
    fun spawnHeadless(context: Context): Headless {
        val app = context.applicationContext
        val engine = spawn(app, ENTRYPOINT, null)
        val owner = Any()
        try {
            ContractWiring.attach(app, engine, leaseOwner = owner)
        } catch (e: Throwable) {
            engine.destroy()
            throw e
        }
        return Headless(engine, owner)
    }

    /**
     * Starts the popup's engine on [POPUP_ENTRYPOINT] with [args] (`[txnId, action]`). The caller
     * attaches the host contract and destroys the engine. Main thread.
     */
    fun spawnPopup(context: Context, args: List<String>): FlutterEngine =
        spawn(context.applicationContext, POPUP_ENTRYPOINT, args)

    private fun spawn(app: Context, entrypoint: String, args: List<String>?): FlutterEngine {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(app)
        loader.ensureInitializationComplete(app, null)
        val g = group ?: FlutterEngineGroup(app).also { group = it }
        val entry = DartExecutor.DartEntrypoint(loader.findAppBundlePath(), entrypoint)
        return g.createAndRunEngine(
            FlutterEngineGroup.Options(app).setDartEntrypoint(entry).setDartEntrypointArgs(args),
        )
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

/** A headless engine and the lease owner its host uses. */
class Headless(val engine: FlutterEngine, val leaseOwner: Any)

/** The real [LeasePort] for one engine's host: the lease is process-wide, held by [owner]. */
class AndroidLeasePort(private val owner: Any = Any()) : LeasePort {
    override fun acquire(timeoutMs: Long) = IngestLease.tryAcquire(owner, timeoutMs)

    override fun release() = IngestLease.release(owner)

    override fun backgroundReadDone() = EngineHub.readDone()

    override fun ledgerChangedElsewhere() = EngineHub.ledgerChanged()
}
