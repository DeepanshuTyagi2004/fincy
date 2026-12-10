package com.fincy.fincy.alerts

/** The cross-process ingest lease and the signals between the app and background reading. */
interface LeasePort {
    /** Takes the lease, waiting up to [timeoutMs]; false when it could not be had. */
    fun acquire(timeoutMs: Long): Boolean

    fun release()

    /** The background read is finished. */
    fun backgroundReadDone()

    /** Tells the other processes the ledger changed here. */
    fun ledgerChangedElsewhere()

    /** No lease wired: always granted, signals ignored. */
    object None : LeasePort {
        override fun acquire(timeoutMs: Long) = true
        override fun release() {}
        override fun backgroundReadDone() {}
        override fun ledgerChangedElsewhere() {}
    }
}
