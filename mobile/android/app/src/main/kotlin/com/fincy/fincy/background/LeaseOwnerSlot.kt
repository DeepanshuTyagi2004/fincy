package com.fincy.fincy.background

/**
 * The ingest-lease owner of one activity's engine. A new engine setup replaces the owner and a
 * cleanup drops it; either way a lease the old engine's Dart still held is released, so it
 * cannot block later reads until the process dies.
 */
class LeaseOwnerSlot {
    private var owner: Any? = null

    /** Releases the previous owner's lease, if any, and returns a fresh owner. */
    @Synchronized
    fun replace(): Any {
        owner?.let { IngestLease.release(it) }
        return Any().also { owner = it }
    }

    @Synchronized
    fun release() {
        owner?.let { IngestLease.release(it) }
        owner = null
    }
}
