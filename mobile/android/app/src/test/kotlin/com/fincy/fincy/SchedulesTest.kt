package com.fincy.fincy

import com.fincy.fincy.background.ReadAgain
import com.fincy.fincy.background.ReadLoop
import com.fincy.fincy.background.ReadQueue
import com.fincy.fincy.background.ReadSignal
import com.fincy.fincy.background.Schedules
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Before
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SchedulesTest {
    private class FakeQueue : ReadQueue {
        var enqueued = 0
        override fun enqueue() { enqueued++ }
    }

    @Before
    fun cold() {
        ReadAgain.consume()
        ReadLoop.resetForTest()
    }

    @After
    fun reset() { ReadAgain.consume() }

    private fun rounds(round: () -> Boolean = { true }): Int = runBlocking {
        var n = 0
        ReadLoop.run { n++; round() }
        n
    }

    @Test
    fun kickAlwaysFlagsAndEnqueues() {
        val q = FakeQueue()
        Schedules.kick(q)
        assertTrue(ReadAgain.consume())
        assertEquals(1, q.enqueued)
    }

    @Test
    fun kickAfterTheLastConsumeCausesOneMoreRead() {
        Schedules.kick(FakeQueue())
        assertEquals(1, rounds())
        Schedules.kick(FakeQueue())
        assertEquals(1, rounds())
    }

    @Test
    fun aColdProcessWithNoFlagStillReadsOnce() {
        // The flag is memory only: a worker started after the process died finds it unset.
        assertEquals(1, rounds())
    }

    @Test
    fun aChainedWorkerWithNothingOwedRunsNoRound() {
        Schedules.kick(FakeQueue())
        assertEquals(1, rounds())
        // Warm process, the kick was taken by the first worker.
        assertEquals(0, rounds())
    }

    @Test
    fun aBurstOfKicksQueuesManyWorkersButReadsTwiceAtMost() {
        // Ten kicks before the first worker starts: it takes the flag and reads once.
        repeat(10) { Schedules.kick(FakeQueue()) }
        var total = rounds()
        // The nine workers chained behind it find nothing owed.
        repeat(9) { total += rounds() }
        assertEquals(1, total)
    }

    @Test
    fun aBurstDuringARunningReadEarnsOneFollowUpAndTheChainedWorkersNone() {
        Schedules.kick(FakeQueue())
        var n = 0
        runBlocking {
            ReadLoop.run {
                n++
                if (n == 1) repeat(9) { Schedules.kick(FakeQueue()) }
                true
            }
        }
        assertEquals(2, n)
        repeat(9) { n += rounds() }
        assertEquals(2, n)
    }

    @Test
    fun aKickAfterTheLastRoundStillEarnsAWorkerRound() {
        Schedules.kick(FakeQueue())
        assertEquals(1, rounds())
        Schedules.kick(FakeQueue())
        assertEquals(1, rounds())
        assertEquals(0, rounds())
    }

    @Test
    fun aRoundThatThrowsLeavesTheKickOwed() {
        Schedules.kick(FakeQueue())
        try {
            runBlocking { ReadLoop.run { throw IllegalStateException("boom") } }
            org.junit.Assert.fail("expected the throw")
        } catch (e: IllegalStateException) {
            // rethrown
        }
        assertEquals(1, rounds())
        assertEquals(0, rounds())
    }

    @Test
    fun aCancelledRoundLeavesTheKickOwed() {
        Schedules.kick(FakeQueue())
        try {
            runBlocking { ReadLoop.run { throw kotlinx.coroutines.CancellationException("stop") } }
            org.junit.Assert.fail("expected the cancellation")
        } catch (e: kotlinx.coroutines.CancellationException) {
            // rethrown
        }
        assertEquals(1, rounds())
    }

    @Test
    fun aColdProcessRunsOneRoundEvenWithNoFlag() {
        assertEquals(1, rounds())
        assertEquals(0, rounds())
    }

    @Test
    fun severalKicksDuringOneReadCauseAtMostOneExtra() {
        Schedules.kick(FakeQueue())
        var n = 0
        runBlocking {
            ReadLoop.run {
                n++
                if (n == 1) repeat(3) { Schedules.kick(FakeQueue()) }
                true
            }
        }
        assertEquals(2, n)
    }

    @Test
    fun timeoutIsRetriedOnceThenGivenUp() {
        Schedules.kick(FakeQueue())
        assertEquals(2, rounds { false })
        Schedules.kick(FakeQueue())
        var n = 0
        assertEquals(2, rounds { n++ > 0 })
    }

    @Test
    fun consumeClears() {
        ReadAgain.set()
        assertTrue(ReadAgain.consume())
        assertFalse(ReadAgain.consume())
    }

    @Test
    fun doneWithNoArmedWaiterIsIgnored() {
        val s = ReadSignal()
        s.done()
        val w = s.arm()
        assertFalse(w.isCompleted)
        s.done()
        assertTrue(w.isCompleted)
    }

    @Test
    fun doneAfterDisarmDoesNotCompleteAStaleWaiter() {
        val s = ReadSignal()
        val w = s.arm()
        s.disarm()
        s.done()
        assertFalse(w.isCompleted)
    }

    @Test
    fun uniqueNameIsFixed() = assertEquals("fincy-read", Schedules.UNIQUE_NAME)
}
