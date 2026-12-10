package com.fincy.fincy.background

import kotlinx.coroutines.CompletableDeferred

/** The "background read is done" signal: only an armed waiter is completed. */
class ReadSignal {
    private var waiter: CompletableDeferred<Unit>? = null

    /** Arms a fresh waiter; create it before starting the read. */
    @Synchronized
    fun arm(): CompletableDeferred<Unit> = CompletableDeferred<Unit>().also { waiter = it }

    /** Completes the armed waiter, if any; a call with none armed is ignored. */
    @Synchronized
    fun done() {
        waiter?.complete(Unit)
        waiter = null
    }

    /** Drops the waiter (after completion or a timeout). */
    @Synchronized
    fun disarm() {
        waiter = null
    }
}
