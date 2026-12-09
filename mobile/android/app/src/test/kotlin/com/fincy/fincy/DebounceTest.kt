package com.fincy.fincy

import com.fincy.fincy.live.Cancel
import com.fincy.fincy.live.Debounce
import com.fincy.fincy.live.Scheduler
import org.junit.Assert.assertEquals
import org.junit.Test

/** A fake clock: tasks run when [advance] passes their due time. */
private class FakeScheduler : Scheduler {
    private class Entry(val due: Long, val task: () -> Unit, var cancelled: Boolean = false)

    private var now = 0L
    private val entries = mutableListOf<Entry>()

    override fun schedule(delayMs: Long, task: () -> Unit): Cancel {
        val e = Entry(now + delayMs, task)
        entries += e
        return Cancel { e.cancelled = true }
    }

    fun advance(ms: Long) {
        now += ms
        entries.filter { !it.cancelled && it.due <= now }.sortedBy { it.due }.forEach {
            it.cancelled = true
            it.task()
        }
    }
}

class DebounceTest {
    private val clock = FakeScheduler()
    private var runs = 0
    private val debounce = Debounce(clock, 400) { runs++ }

    @Test
    fun `three triggers within the delay run once, after the last`() {
        debounce.trigger()
        clock.advance(100)
        debounce.trigger()
        clock.advance(100)
        debounce.trigger()
        clock.advance(399)
        assertEquals(0, runs)
        clock.advance(1)
        assertEquals(1, runs)
    }

    @Test
    fun `two bursts a second apart run twice`() {
        debounce.trigger()
        clock.advance(400)
        clock.advance(600)
        debounce.trigger()
        clock.advance(400)
        assertEquals(2, runs)
    }

    @Test
    fun `cancel before the delay runs nothing`() {
        debounce.trigger()
        clock.advance(200)
        debounce.cancel()
        clock.advance(1000)
        assertEquals(0, runs)
    }

    @Test
    fun `cancel with nothing pending is harmless and the debounce still works`() {
        debounce.cancel()
        debounce.trigger()
        clock.advance(400)
        assertEquals(1, runs)
    }
}
