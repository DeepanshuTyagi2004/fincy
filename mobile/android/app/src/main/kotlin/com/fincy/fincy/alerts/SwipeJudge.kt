package com.fincy.fincy.alerts

/**
 * One swipe of a payment notification: its receiver ran from [atMillis] to [doneAtMillis].
 * [decided] swipes stay only as neighbours for later ones.
 */
data class Swipe(
    val txnId: Long,
    val category: String,
    val atMillis: Long,
    val decided: Boolean = false,
    val doneAtMillis: Long = atMillis,
)

/** [accept] are confirmed as Yes; [drop] are left unsorted in Today. */
data class Verdict(val accept: List<Swipe>, val drop: List<Swipe>)

/**
 * Tells a deliberate swipe from a group swipe ("clear all" or a swipe of the whole stack),
 * which fires one swipe per payment within moments and must confirm nothing (#170).
 */
object SwipeJudge {
    const val SWIPE_HOLD_MS = 500L
    private const val CLEAR_MARGIN_MS = 60_000L

    /** A swipe counts only while unlocked and more than a minute before the notification clears itself. */
    fun accepts(locked: Boolean, now: Long, clearAt: Long): Boolean =
        !locked && now < clearAt - CLEAR_MARGIN_MS

    /**
     * Judges the undecided swipes that have waited out the hold; younger ones are left for their
     * own receiver. Every swipe in [all], decided or not, counts as a neighbour: a swipe is dropped
     * when another lies within the hold of it, on either side. The gap runs from the end of the
     * earlier receiver to the start of the later one, as the later broadcast could not arrive sooner.
     */
    fun decide(all: List<Swipe>, now: Long): Verdict {
        val mature = all.filter { !it.decided && it.doneAtMillis <= now - SWIPE_HOLD_MS }
        val (drop, accept) = mature.partition { s ->
            all.any { it !== s && maxOf(it.atMillis, s.atMillis) - minOf(it.doneAtMillis, s.doneAtMillis) < SWIPE_HOLD_MS }
        }
        return Verdict(accept, drop)
    }
}
