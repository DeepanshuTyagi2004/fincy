package com.fincy.fincy.background

import java.util.Collections
import java.util.WeakHashMap
import java.util.concurrent.Semaphore
import java.util.concurrent.TimeUnit

/**
 * One ingest at a time in this process: the app engine, the headless engine and the popup
 * all write the same ledger. Fair. The lease has an owner (one per engine's host), so an
 * engine destroyed while it holds the lease can be cleaned up with [retire] for that owner
 * alone; a release by anyone else, or a second release, does nothing. A retired owner is never
 * granted the lease again: its acquire may still be waiting when its engine goes. There is no
 * expiry: taking the lease from a live holder would let two readers run.
 */
object IngestLease {
    private val permit = Semaphore(1, true)
    private var holder: Any? = null
    private val retired = Collections.newSetFromMap(WeakHashMap<Any, Boolean>())

    /** False when it could not be had within [timeoutMs]. */
    fun tryAcquire(owner: Any, timeoutMs: Long): Boolean {
        val got = try {
            permit.tryAcquire(timeoutMs.coerceAtLeast(0L), TimeUnit.MILLISECONDS)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
            false
        }
        if (!got) return false
        synchronized(this) {
            if (owner in retired) {
                permit.release()
                return false
            }
            holder = owner
        }
        return true
    }

    /** [owner]'s engine is gone: frees what it holds and refuses it from now on. */
    @Synchronized
    fun retire(owner: Any) {
        retired.add(owner)
        release(owner)
    }

    @Synchronized
    fun release(owner: Any) {
        if (holder !== owner) return
        holder = null
        permit.release()
    }
}
