package com.fincy.fincy.background

import java.util.concurrent.Semaphore
import java.util.concurrent.TimeUnit

/**
 * One ingest at a time in this process: the app engine, the headless engine and the popup
 * all write the same ledger. Fair, and not owner-bound: Dart takes and releases it through
 * separate platform calls that may land on different threads. A release with nothing held
 * is ignored, so a stray one cannot let two ingests in.
 */
object IngestLease {
    private val permit = Semaphore(1, true)

    /** False when it could not be had within [timeoutMs]. */
    fun tryAcquire(timeoutMs: Long): Boolean =
        try {
            permit.tryAcquire(timeoutMs.coerceAtLeast(0L), TimeUnit.MILLISECONDS)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
            false
        }

    @Synchronized
    fun release() {
        if (permit.availablePermits() == 0) permit.release()
    }
}
