package com.fincy.fincy.alerts

import android.content.Context

/**
 * Swipes waiting out the group hold. Lines `id:atMillis:decided:category` (a category key never
 * holds a colon or a line break). Judged swipes stay a little while as neighbours, so a late
 * receiver still sees the swipe its group dropped. Holds no message text; nothing here logs.
 */
class PendingSwipes(private val store: KeyValue) {
    fun add(swipe: Swipe): Unit = synchronized(lock) {
        if (swipe.category.isBlank() || swipe.category.any { it == '\n' || it == '\r' || it == ':' }) return
        write(read().filterNot { it.txnId == swipe.txnId } + swipe)
    }

    /** Judges the mature swipes, marks them decided, prunes the ones older than twice the hold. */
    fun settle(now: Long): Verdict = synchronized(lock) {
        val all = read()
        val verdict = SwipeJudge.decide(all, now)
        val judged = (verdict.accept + verdict.drop).map { it.txnId }.toSet()
        val cutoff = now - 2 * SwipeJudge.SWIPE_HOLD_MS
        val kept = all
            .map { if (it.txnId in judged) it.copy(decided = true) else it }
            .filter { it.atMillis >= cutoff }
        if (kept.isEmpty()) store.put(null) else write(kept)
        verdict
    }

    /** True while a swipe still waits for its verdict (the hold has not passed for it yet). */
    fun hasUndecided(): Boolean = synchronized(lock) { read().any { !it.decided } }

    private fun read(): List<Swipe> = store.get().orEmpty().lineSequence().mapNotNull(::parse).toList()

    private fun write(all: List<Swipe>) =
        store.put(all.joinToString("\n") { "${it.txnId}:${it.atMillis}:${if (it.decided) 1 else 0}:${it.category}" })

    // A corrupt line is skipped, never echoed.
    private fun parse(line: String): Swipe? {
        val parts = line.split(':', limit = 4)
        if (parts.size < 4 || parts[3].isBlank()) return null
        val id = parts[0].toLongOrNull() ?: return null
        val at = parts[1].toLongOrNull() ?: return null
        return Swipe(id, parts[3], at, parts[2] == "1")
    }

    companion object {
        private val lock = Any()

        fun of(context: Context): PendingSwipes =
            PendingSwipes(PrefsKeyValue(context.applicationContext, "fincy_alert_swipes", "swipes"))
    }
}
