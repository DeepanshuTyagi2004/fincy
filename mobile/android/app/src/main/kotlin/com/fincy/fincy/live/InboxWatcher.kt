package com.fincy.fincy.live

import android.content.ContentResolver
import android.database.ContentObserver
import android.os.Handler
import android.provider.Telephony

/** [Scheduler] on a [Handler]'s looper. */
class HandlerScheduler(private val handler: Handler) : Scheduler {
    override fun schedule(delayMs: Long, task: () -> Unit): Cancel {
        val r = Runnable { task() }
        handler.postDelayed(r, delayMs)
        return Cancel { handler.removeCallbacks(r) }
    }
}

/**
 * Watches the SMS store and triggers [debounce] on every change; the
 * debounce's own action does the signalling. Thin Android glue: the timing
 * rules live in [Debounce] and are tested there. Needs no permission and never
 * reads the changed row.
 */
class InboxWatcher(
    private val resolver: ContentResolver,
    handler: Handler,
    private val debounce: Debounce,
) {
    private val observer = object : ContentObserver(handler) {
        override fun onChange(selfChange: Boolean) {
            debounce.trigger()
        }
    }
    private var registered = false

    fun register() {
        if (registered) return
        resolver.registerContentObserver(Telephony.Sms.CONTENT_URI, true, observer)
        registered = true
    }

    /** Stops observing and drops a pending debounced signal. */
    fun unregister() {
        debounce.cancel()
        if (!registered) return
        resolver.unregisterContentObserver(observer)
        registered = false
    }
}
