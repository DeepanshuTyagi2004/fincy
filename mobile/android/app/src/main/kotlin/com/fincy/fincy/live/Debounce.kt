package com.fincy.fincy.live

/** Cancels one scheduled task. */
fun interface Cancel {
    fun cancel()
}

/** Runs a task after a delay; a seam so JVM tests use a fake clock. */
interface Scheduler {
    fun schedule(delayMs: Long, task: () -> Unit): Cancel
}

/**
 * Trailing debounce: [run] fires [delayMs] after the last [trigger]. Used from
 * one thread (the main looper). [cancel] drops a pending run.
 */
class Debounce(
    private val scheduler: Scheduler,
    private val delayMs: Long,
    private val run: () -> Unit,
) {
    private var pending: Cancel? = null

    fun trigger() {
        pending?.cancel()
        pending = scheduler.schedule(delayMs) {
            pending = null
            run()
        }
    }

    fun cancel() {
        pending?.cancel()
        pending = null
    }
}
