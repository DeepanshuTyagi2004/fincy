package com.fincy.fincy

import com.fincy.fincy.alerts.AcceptQueue
import com.fincy.fincy.alerts.KeyValue
import com.fincy.fincy.alerts.PendingSwipes
import com.fincy.fincy.alerts.Swipe
import com.fincy.fincy.alerts.SwipeJudge.SWIPE_HOLD_MS as H
import com.fincy.fincy.alerts.SwipeSettler
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SwipeSettlerTest {
    private class MemoryKeyValue(var value: String? = null) : KeyValue {
        override fun get() = value
        override fun put(value: String?) { this.value = value }
    }

    private val t = 100_000L
    private val swipes = PendingSwipes(MemoryKeyValue())
    private val queue = AcceptQueue(MemoryKeyValue())
    private val cancelled = mutableListOf<Long>()
    private var kicks = 0

    private fun run(now: Long, allowed: Boolean = true) =
        SwipeSettler.run(swipes, queue, allowed, now, { cancelled += it }, { kicks++ })

    @Test
    fun `three swipes a few ms apart are all dropped by one settle`() {
        swipes.add(Swipe(1, "food", t))
        swipes.add(Swipe(2, "food", t + 20))
        swipes.add(Swipe(3, "food", t + 45))
        assertFalse(run(t + 45 + H + 200))
        assertTrue(queue.peek().isEmpty())
        assertTrue(cancelled.isEmpty())
        assertEquals(0, kicks)
    }

    @Test
    fun `a group swipe on a cold start confirms nothing`() {
        // The first receiver is slow (the process is starting), so the next broadcast of the
        // group is only delivered, and stamped, after it ends.
        var now = t
        swipes.record(Swipe(1, "food", now), schedule = { now += 900 }, clock = { now })
        now += 5
        swipes.record(Swipe(2, "food", now), schedule = { now += 20 }, clock = { now })
        assertFalse(run(now + H + 200))
        assertTrue(queue.peek().isEmpty())
    }

    @Test
    fun `a deliberate swipe after a slow one is still two single swipes`() {
        var now = t
        swipes.record(Swipe(1, "food", now), schedule = { now += 900 }, clock = { now })
        assertTrue(run(now + H - 1)) // not judged until the hold after the receiver ended
        run(now + H)
        now += 2 * H
        swipes.record(Swipe(2, "food", now), schedule = {}, clock = { now })
        run(now + H)
        assertEquals(listOf(1L to "food", 2L to "food"), queue.peek())
    }

    @Test
    fun `a failed schedule still stamps the end of the swipe`() {
        var now = t
        runCatching { swipes.record(Swipe(1, "food", now), schedule = { now += 900; error("x") }, clock = { now }) }
        swipes.add(Swipe(2, "food", now + 5))
        run(now + 5 + H)
        assertTrue(queue.peek().isEmpty())
    }

    @Test
    fun `a single swipe is accepted, cancelled and read`() {
        swipes.add(Swipe(7, "food", t))
        assertFalse(run(t + H + 200))
        assertEquals(listOf(7L to "food"), queue.peek())
        assertEquals(listOf(7L), cancelled)
        assertEquals(1, kicks)
    }

    @Test
    fun `two swipes exactly the hold apart are both accepted`() {
        swipes.add(Swipe(1, "food", t))
        swipes.add(Swipe(2, "shopping", t + H))
        run(t + 2 * H + 200)
        assertEquals(listOf(1L to "food", 2L to "shopping"), queue.peek())
    }

    @Test
    fun `alerts off judges but writes nothing`() {
        swipes.add(Swipe(7, "food", t))
        assertFalse(run(t + H + 200, allowed = false))
        assertTrue(queue.peek().isEmpty())
        assertEquals(0, kicks)
    }

    @Test
    fun `a swipe younger than the hold asks to run again`() {
        swipes.add(Swipe(7, "food", t))
        assertTrue(run(t + H / 2))
        assertTrue(queue.peek().isEmpty())
    }
}
