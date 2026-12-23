package com.fincy.fincy.background

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.work.CoroutineWorker
import androidx.work.ForegroundInfo
import androidx.work.WorkerParameters
import com.fincy.fincy.R
import com.fincy.fincy.inbox.ContentResolverInboxSource
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Reads new messages while the app is closed or backgrounded: pings the live app engine, or
 * starts a headless one, and waits for Dart's `backgroundReadDone`. A kick that arrived during
 * the read ([ReadAgain]) earns one more round, and a timeout one retry ([ReadLoop]). The ingest lease is taken by Dart itself.
 */
class ReadWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        // The periodic Gmail job never reads itself: it chains the one-shot unique read, so a
        // periodic run and a kick never run two reads (one engine, one waiter) at once.
        if (Schedules.PERIODIC_TAG in tags) {
            // A permission revoked since the app last ran: stop instead of waking engines. The
            // app's next open re-sends the flag and queues the job again.
            if (GmailBackground.of(applicationContext).effective && AlertsSwitch.mayRead(applicationContext)) {
                Schedules.kickRead(applicationContext)
            } else {
                WorkPeriodicRead(applicationContext).cancel()
            }
            return Result.success()
        }
        var headless: Headless? = null
        try {
            ReadLoop.run {
                ArrivingSms.take()?.let { awaitInbox(it) }
                val waiter = EngineHub.newWaiter()
                withContext(Dispatchers.Main) {
                    val app = EngineHub.appEngine
                    when {
                        app != null -> EngineHub.requestRead(app)
                        headless == null -> headless = EngineHub.spawnHeadless(applicationContext)
                        else -> EngineHub.requestRead(headless!!.engine)
                    }
                }
                val finished = withTimeoutOrNull(READ_TIMEOUT_MS) { waiter.await() } != null
                EngineHub.clearWaiter()
                finished
            }
        } finally {
            val h = headless
            if (h != null) {
                // Also on cancellation: a leaked engine would keep running Dart.
                withContext(NonCancellable + Dispatchers.Main) {
                    h.engine.destroy()
                    // Dart may have held, or still be waiting on, the lease when the engine died.
                    IngestLease.retire(h.leaseOwner)
                }
            }
        }
        return Result.success()
    }

    private suspend fun awaitInbox(since: Long) = withContext(Dispatchers.IO) {
        val inbox = ContentResolverInboxSource(applicationContext.contentResolver)
        ArrivingSms.await(since, { inbox.top()?.dateMillis }, { delay(it) })
    }

    // Expedited work before Android 12 runs as a foreground service: a silent notification.
    override suspend fun getForegroundInfo(): ForegroundInfo {
        val nm = applicationContext.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    applicationContext.getString(R.string.background_read_channel),
                    NotificationManager.IMPORTANCE_MIN,
                ),
            )
        }
        val n = NotificationCompat.Builder(applicationContext, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(applicationContext.getString(R.string.background_read_title))
            .setOngoing(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .build()
        return ForegroundInfo(NOTIFICATION_ID, n)
    }

    private companion object {
        const val CHANNEL_ID = "background_read"
        const val NOTIFICATION_ID = 7001
        const val READ_TIMEOUT_MS = 60_000L
    }
}

/** The worker's round logic, apart from engines so the JVM can test it. */
object ReadLoop {
    @Volatile
    private var started = false

    /** Back to a cold process; for tests. */
    internal fun resetForTest() { started = false }

    /**
     * Runs [round] at least once, then once more per kick that arrived meanwhile ([ReadAgain]); [round] returns false on a timeout. A
     * timeout is retried once, then given up (the next kick or app open reads again).
     */
    suspend fun run(round: suspend () -> Boolean) {
        // The flag is memory only, so the first worker of a fresh process finds it unset: it
        // still runs a round (a read is idempotent under the lease). Later workers run only for
        // a kick nobody has taken yet: a worker chained behind a burst finds the flag taken.
        val owed = ReadAgain.consume()
        if (!owed && started) return
        started = true
        var retried = false
        try {
            do {
                if (!round() && !retried) {
                    retried = true
                    ReadAgain.set()
                }
            } while (ReadAgain.consume())
        } catch (e: Throwable) {
            // Also a cancellation: the kick taken above is still owed, so the next worker reads.
            ReadAgain.set()
            throw e
        }
    }
}
