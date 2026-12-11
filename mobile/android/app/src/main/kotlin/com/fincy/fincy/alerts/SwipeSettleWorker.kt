package com.fincy.fincy.alerts

import android.content.Context
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.Worker
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import com.fincy.fincy.background.AlertsSwitch
import com.fincy.fincy.background.Schedules
import java.util.concurrent.TimeUnit

/**
 * Judges the recorded swipes once the hold has passed (#169, #170). Broadcasts reach
 * [AlertAcceptReceiver] one at a time, so a group swipe is only seen as a group here, after
 * every child has been recorded. Each new swipe replaces the queued work, which pushes the
 * judging out. Runs only while payment alerts are on (#144).
 */
class SwipeSettleWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        val swipes = PendingSwipes.of(applicationContext)
        val port = AndroidAlertPort(applicationContext)
        val allowed = AlertsSwitch.mayRead(applicationContext)
        val again = SwipeSettler.run(
            swipes = swipes,
            queue = AcceptQueue.of(applicationContext),
            allowed = allowed,
            now = System.currentTimeMillis(),
            cancel = port::cancel,
            kickRead = { Schedules.kickReadAndWait(applicationContext, WAIT_MS) },
        )
        if (again) schedule(applicationContext)
        return Result.success()
    }

    companion object {
        const val UNIQUE_NAME = "fincy-swipe-settle"
        private const val WAIT_MS = 4_000L
        private const val DELAY_SLACK_MS = 200L

        /** Replaces any queued judging, so each new swipe waits a full hold from itself. */
        fun schedule(context: Context) {
            val request = OneTimeWorkRequestBuilder<SwipeSettleWorker>()
                .setInitialDelay(SwipeJudge.SWIPE_HOLD_MS + DELAY_SLACK_MS, TimeUnit.MILLISECONDS)
                .build()
            WorkManager.getInstance(context.applicationContext)
                .enqueueUniqueWork(UNIQUE_NAME, ExistingWorkPolicy.REPLACE, request)
                .result.get(WAIT_MS, TimeUnit.MILLISECONDS)
        }
    }
}

/** The worker's decision, apart from WorkManager so the JVM can test it. */
object SwipeSettler {
    /**
     * Judges the swipes at [now]. Accepted ones take the Yes path (queue, cancel, read) only when
     * [allowed]; dropped ones write nothing. Returns true when a swipe is still younger than the
     * hold and the worker must run again.
     */
    fun run(
        swipes: PendingSwipes,
        queue: AcceptQueue,
        allowed: Boolean,
        now: Long,
        cancel: (List<Long>) -> Unit,
        kickRead: () -> Unit,
    ): Boolean {
        val accepted = swipes.settle(now).accept
        if (allowed && accepted.isNotEmpty()) {
            accepted.forEach { queue.add(it.txnId, it.category) }
            cancel(accepted.map { it.txnId })
            kickRead()
        }
        return swipes.hasUndecided()
    }
}
