package com.fincy.fincy

import com.fincy.fincy.alerts.Swipe
import com.fincy.fincy.alerts.SwipeJudge
import com.fincy.fincy.alerts.SwipeJudge.SWIPE_HOLD_MS as H
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SwipeJudgeTest {
    private val t = 100_000L
    private fun swipe(id: Long, at: Long, decided: Boolean = false) = Swipe(id, "food", at, decided)

    @Test
    fun acceptsOnlyUnlockedBeforeClearTimeMinusAMinute() {
        val clearAt = 1_000_000L
        assertTrue(SwipeJudge.accepts(false, clearAt - 60_001, clearAt))
        assertFalse(SwipeJudge.accepts(false, clearAt - 60_000, clearAt))
        assertFalse(SwipeJudge.accepts(true, 0, clearAt))
    }

    @Test
    fun aLoneMatureSwipeIsAccepted() {
        val a = swipe(1, t)
        val v = SwipeJudge.decide(listOf(a), t + H)
        assertEquals(listOf(a), v.accept)
        assertTrue(v.drop.isEmpty())
    }

    @Test
    fun aYoungSwipeIsLeftAlone() {
        val v = SwipeJudge.decide(listOf(swipe(1, t)), t + H - 1)
        assertTrue(v.accept.isEmpty() && v.drop.isEmpty())
    }

    @Test
    fun twoSwipesInsideTheHoldAreBothDropped() {
        val a = swipe(1, t)
        val b = swipe(2, t + H / 2)
        val v = SwipeJudge.decide(listOf(a, b), t + H / 2 + H)
        assertTrue(v.accept.isEmpty())
        assertEquals(listOf(a, b), v.drop)
    }

    @Test
    fun twoSwipesFurtherApartAreBothAccepted() {
        val a = swipe(1, t)
        val b = swipe(2, t + H + 100)
        val v = SwipeJudge.decide(listOf(a, b), t + H + 100 + H)
        assertEquals(listOf(a, b), v.accept)
        assertTrue(v.drop.isEmpty())
    }

    @Test
    fun threeSwipesInARowAreAllDropped() {
        val all = listOf(swipe(1, t), swipe(2, t + 10), swipe(3, t + 20))
        val v = SwipeJudge.decide(all, t + 20 + H)
        assertTrue(v.accept.isEmpty())
        assertEquals(all, v.drop)
    }

    @Test
    fun aDecidedSwipeIsNeverJudgedAgainButStillCountsAsANeighbour() {
        val a = swipe(1, t, decided = true)
        val b = swipe(2, t + H / 2)
        val v = SwipeJudge.decide(listOf(a, b), t + H / 2 + H)
        assertEquals(listOf(b), v.drop)
        assertTrue(v.accept.isEmpty())
    }
}
