package com.fincy.fincy.alerts

import android.content.Context

/**
 * Swipes waiting out the group hold. Lines `id:atMillis:doneAtMillis:decided:category` (a category key never
 * holds a colon or a line break). Judged swipes stay a little while as neighbours, so a late
 * receiver still sees the swipe its group dropped. Holds no message text; nothing here logs.
 */
class PendingSwipes(private val store: KeyValue) {
    fun add(swipe: Swipe): Unit = synchronized(lock) {
        if (swipe.category.isBlank() || swipe.category.any { it == '\n' || it == '\r' || it == ':' }) return
        write(read().filterNot { it.txnId == swipe.txnId } + swipe)
    }

    /**
     * The receiver's whole work for one swipe. Broadcasts arrive one at a time, so the next
     * swipe of a group waits for this to end; on a cold start that alone can outlast the hold.
     * The end is stamped too, so [SwipeJudge] still sees the two as neighbours.
     */
    fun record(swipe: Swipe, schedule: () -> Unit, clock: () -> Long) {
        add(swipe)
        try {
            schedule()
        } finally {
            finished(swipe.txnId, clock())
        }
    }

    private fun finished(txnId: Long, now: Long): Unit = synchronized(lock) {
        write(read().map { if (it.txnId == txnId) it.copy(doneAtMillis = now) else it })
    }

    /** Judges the mature swipes, marks them decided, prunes the ones older than twice the hold. */
    fun settle(now: Long): Verdict = synchronized(lock) {
        val all = read()
        val verdict = SwipeJudge.decide(all, now)
        val judged = (verdict.accept + verdict.drop).map { it.txnId }.toSet()
        val cutoff = now - 2 * SwipeJudge.SWIPE_HOLD_MS
        val kept = all
            .map { if (it.txnId in judged) it.copy(decided = true) else it }
            .filter { it.doneAtMillis >= cutoff }
        if (kept.isEmpty()) store.put(null) else write(kept)
        verdict
    }

    /** True while a swipe still waits for its verdict (the hold has not passed for it yet). */
    fun hasUndecided(): Boolean = synchronized(lock) { read().any { !it.decided } }

    private fun read(): List<Swipe> = store.get().orEmpty().lineSequence().mapNotNull(::parse).toList()

    private fun write(all: List<Swipe>) =
        store.put(all.joinToString("\n") { "${it.txnId}:${it.atMillis}:${it.doneAtMillis}:${if (it.decided) 1 else 0}:${it.category}" })

    // A corrupt line is skipped, never echoed.
    private fun parse(line: String): Swipe? {
        val parts = line.split(':', limit = 5)
        if (parts.size < 5 || parts[4].isBlank()) return null
        val id = parts[0].toLongOrNull() ?: return null
        val at = parts[1].toLongOrNull() ?: return null
        val done = parts[2].toLongOrNull() ?: return null
        return Swipe(id, parts[4], at, parts[3] == "1", done)
    }

    companion object {
        private val lock = Any()

        fun of(context: Context): PendingSwipes =
            PendingSwipes(PrefsKeyValue(context.applicationContext, "fincy_alert_swipes", "swipes"))
    }
}
