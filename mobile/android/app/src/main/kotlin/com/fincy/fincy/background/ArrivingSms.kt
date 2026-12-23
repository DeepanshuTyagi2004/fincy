package com.fincy.fincy.background

import java.util.concurrent.atomic.AtomicLong

/**
 * `SMS_RECEIVED` can reach Fincy before the default SMS app has written the message to the
 * inbox, so a read started at once finds nothing and the payment waits for the next one. The
 * receiver notes the arrival; the worker checks the newest inbox date (no text) a few times
 * before it reads. Memory only: a worker in a new process just reads.
 */
object ArrivingSms {
    private const val CHECKS = 10
    private const val CHECK_GAP_MS = 500L

    /** The row's date is the SMS app's receipt time, which may be a little before ours. */
    private const val SLACK_MS = 5_000L

    private val heardAt = AtomicLong()

    fun expect(atMillis: Long) = heardAt.set(atMillis)

    /** The arrival still to wait for, once. */
    fun take(): Long? = heardAt.getAndSet(0).takeIf { it > 0 }

    /**
     * Returns when the inbox holds a row from about [since] on, after five seconds at most.
     * An inbox that cannot be queried is left to the read itself.
     */
    suspend fun await(since: Long, newestMillis: () -> Long?, pause: suspend (Long) -> Unit) {
        repeat(CHECKS) {
            val newest = try {
                newestMillis()
            } catch (_: Exception) {
                return
            }
            if (newest != null && newest >= since - SLACK_MS) return
            pause(CHECK_GAP_MS)
        }
    }
}
