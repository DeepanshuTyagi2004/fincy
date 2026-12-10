package com.fincy.fincy.background

import java.util.concurrent.Semaphore
import java.util.concurrent.TimeUnit

/**
 * One ingest at a time in this process: the app engine, the headless engine and the popup
 * all write the same ledger. Fair. The lease has an owner (one per engine's host), so an
 * engine destroyed while it holds the lease can be cleaned up with [release] for that owner
 * alone; a release by anyone else, or a second release, does nothing.
 */
object IngestLease {
    private val permit = Semaphore(1, true)
    private var holder: Any? = null

    /** False when it could not be had within [timeoutMs]. */
    fun tryAcquire(owner: Any, timeoutMs: Long): Boolean {
        val got = try {
            permit.tryAcquire(timeoutMs.coerceAtLeast(0L), TimeUnit.MILLISECONDS)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
            false
        }
        if (got) synchronized(this) { holder = owner }
        return got
    }

    @Synchronized
    fun release(owner: Any) {
        if (holder !== owner) return
        holder = null
        permit.release()
    }
}
