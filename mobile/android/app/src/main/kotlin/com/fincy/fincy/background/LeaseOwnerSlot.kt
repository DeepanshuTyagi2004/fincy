package com.fincy.fincy.background

/**
 * The ingest-lease owner of one activity's engine. A new engine setup replaces the owner and a
 * cleanup drops it; either way the old owner is retired, so a lease its Dart still held, or an
 * acquire it was still waiting on, cannot block later reads until the process dies.
 */
class LeaseOwnerSlot {
    private var owner: Any? = null

    /** Retires the previous owner, if any, and returns a fresh owner. */
    @Synchronized
    fun replace(): Any {
        owner?.let { IngestLease.retire(it) }
        return Any().also { owner = it }
    }

    @Synchronized
    fun release() {
        owner?.let { IngestLease.retire(it) }
        owner = null
    }
}
