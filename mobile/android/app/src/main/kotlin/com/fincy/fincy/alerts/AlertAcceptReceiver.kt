package com.fincy.fincy.alerts

import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.fincy.fincy.background.Schedules

/**
 * The Yes button of a payment notification. The notification goes at once, the answer is
 * queued (ledger id and category key only) and a background read is kicked: its first step
 * hands the queue to the app, which writes the answer. Not exported: only the notification's
 * own PendingIntent reaches it.
 *
 * A swipe of the notification (Android 14+, `via = swipe`) says yes too, but only a single
 * one: it waits [SwipeJudge.SWIPE_HOLD_MS], and a swipe with another near it (a group swipe)
 * confirms nothing (#169, #170).
 */
class AlertAcceptReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val txnId = intent.getLongExtra(AlertActions.EXTRA_TXN_ID, 0L)
        val category = intent.getStringExtra(AlertActions.EXTRA_CATEGORY)
        if (!isValid(txnId, category)) return
        val swipe = intent.getStringExtra(AlertActions.EXTRA_VIA) == AlertActions.VIA_SWIPE
        val now = System.currentTimeMillis()
        if (swipe) {
            val clearAt = intent.getLongExtra(AlertActions.EXTRA_CLEAR_AT, 0L)
            val locked = context.getSystemService(KeyguardManager::class.java)?.isDeviceLocked ?: true
            if (!SwipeJudge.accepts(locked, now, clearAt)) return
            PendingSwipes.of(context).add(Swipe(txnId, category.orEmpty(), now))
        }
        // The process may end once onReceive returns: finish only after the answer is stored
        // and WorkManager has stored the read (bounded wait, off the main thread).
        val pending = goAsync()
        Thread {
            try {
                val accepted = if (swipe) {
                    Thread.sleep(SwipeJudge.SWIPE_HOLD_MS)
                    PendingSwipes.of(context).settle(System.currentTimeMillis()).accept
                        .map { it.txnId to it.category }
                } else {
                    listOf(txnId to category.orEmpty())
                }
                if (accepted.isNotEmpty()) {
                    val queue = AcceptQueue.of(context)
                    accepted.forEach { queue.add(it.first, it.second) }
                    AndroidAlertPort(context).cancel(accepted.map { it.first })
                    Schedules.kickReadAndWait(context, ENQUEUE_WAIT_MS)
                }
            } catch (_: Exception) {
                // A failed step must not crash the process: a stored answer is applied by
                // the next read; one not stored leaves the payment in Today. Never logged.
            } finally {
                pending.finish()
            }
        }.start()
    }

    companion object {
        private const val ENQUEUE_WAIT_MS = 4_000L

        /** A real ledger id and a non-blank category key. */
        fun isValid(txnId: Long, category: String?): Boolean = txnId > 0 && !category.isNullOrBlank()
    }
}
