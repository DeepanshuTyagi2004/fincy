package com.fincy.fincy.live

/** Receives data-free signals while the app is open. */
interface LiveSink {
    fun inboxChanged()

    fun notificationQueued()
}

/**
 * Process-wide hand-off from native producers (the inbox watcher, the
 * notification listener service) to the one open Flutter engine. The service
 * has no engine reference, so it signals here. With no sink attached (app
 * closed or paused) signals are dropped: the next open catches up. Carries no
 * message data.
 */
object LiveSignals {
    @Volatile
    private var sink: LiveSink? = null

    fun attach(sink: LiveSink) {
        this.sink = sink
    }

    /** Detaches [sink] only if it is still the current one. */
    @Synchronized
    fun detach(sink: LiveSink) {
        if (this.sink === sink) this.sink = null
    }

    fun inboxChanged() {
        sink?.inboxChanged()
    }

    fun notificationQueued() {
        sink?.notificationQueued()
    }
}
