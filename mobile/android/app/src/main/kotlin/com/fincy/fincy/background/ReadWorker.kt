package com.fincy.fincy.background

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import androidx.core.app.NotificationCompat
import androidx.work.CoroutineWorker
import androidx.work.ForegroundInfo
import androidx.work.WorkerParameters
import com.fincy.fincy.R
import io.flutter.embedding.engine.FlutterEngine
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Reads new messages while the app is closed or backgrounded: pings the live app engine, or
 * starts a headless one, and waits for Dart's `backgroundReadDone`. A kick that arrived during
 * the read ([ReadAgain]) earns one more round. The ingest lease is taken by Dart itself.
 */
class ReadWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        var headless: FlutterEngine? = null
        try {
            do {
                ReadAgain.consume()
                val waiter = EngineHub.newWaiter()
                withContext(Dispatchers.Main) {
                    val app = EngineHub.appEngine
                    when {
                        app != null -> EngineHub.requestRead(app)
                        headless == null -> headless = EngineHub.spawnHeadless(applicationContext)
                        else -> EngineHub.requestRead(headless!!)
                    }
                }
                withTimeoutOrNull(READ_TIMEOUT_MS) { waiter.await() }
            } while (ReadAgain.consume())
        } finally {
            val engine = headless
            if (engine != null) withContext(Dispatchers.Main) { engine.destroy() }
        }
        return Result.success()
    }

    // Expedited work before Android 12 runs as a foreground service: a silent notification.
    override suspend fun getForegroundInfo(): ForegroundInfo {
        val nm = applicationContext.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Background reading", NotificationManager.IMPORTANCE_MIN),
        )
        val n = NotificationCompat.Builder(applicationContext, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Checking new payments")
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
