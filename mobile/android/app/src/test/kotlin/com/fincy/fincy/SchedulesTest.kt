package com.fincy.fincy

import com.fincy.fincy.background.ReadAgain
import com.fincy.fincy.background.ReadQueue
import com.fincy.fincy.background.Schedules
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SchedulesTest {
    private class FakeQueue(var active: Boolean) : ReadQueue {
        var enqueued = 0
        override fun isActive() = active
        override fun enqueue() { enqueued++ }
    }

    @After
    fun reset() { ReadAgain.consume() }

    @Test
    fun kickWhileRunningSetsReadAgain() {
        val q = FakeQueue(active = true)
        Schedules.kick(q)
        assertTrue(ReadAgain.consume())
        assertEquals(1, q.enqueued) // KEEP policy makes the extra enqueue a no-op
    }

    @Test
    fun kickWhenIdleDoesNotSetReadAgain() {
        val q = FakeQueue(active = false)
        Schedules.kick(q)
        assertFalse(ReadAgain.consume())
        assertEquals(1, q.enqueued)
    }

    @Test
    fun consumeClears() {
        ReadAgain.set()
        assertTrue(ReadAgain.consume())
        assertFalse(ReadAgain.consume())
    }

    @Test
    fun uniqueNameIsFixed() = assertEquals("fincy-read", Schedules.UNIQUE_NAME)
}
