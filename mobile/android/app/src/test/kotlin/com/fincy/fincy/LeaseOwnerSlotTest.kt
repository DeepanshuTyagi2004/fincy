package com.fincy.fincy

import com.fincy.fincy.background.IngestLease
import com.fincy.fincy.background.LeaseOwnerSlot
import org.junit.After
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LeaseOwnerSlotTest {
    private val other = Any()

    @After
    fun reset() = IngestLease.release(other)

    @Test
    fun releaseFreesALeaseTheEngineHeld() {
        val slot = LeaseOwnerSlot()
        assertTrue(IngestLease.tryAcquire(slot.replace(), 50))
        assertFalse(IngestLease.tryAcquire(other, 20))
        slot.release()
        assertTrue(IngestLease.tryAcquire(other, 50))
    }

    @Test
    fun secondSetupReleasesThePreviousOwner() {
        val slot = LeaseOwnerSlot()
        assertTrue(IngestLease.tryAcquire(slot.replace(), 50))
        val second = slot.replace()
        assertTrue(IngestLease.tryAcquire(second, 50))
        slot.release()
    }

    @Test
    fun releaseWithNothingHeldIsHarmless() {
        val slot = LeaseOwnerSlot()
        slot.release()
        slot.replace()
        slot.release()
        slot.release()
        assertTrue(IngestLease.tryAcquire(other, 50))
    }

    @Test
    fun aClosedEnginesLateAcquireDoesNotKeepTheLease() {
        val slot = LeaseOwnerSlot()
        val gone = slot.replace()
        slot.release()
        assertFalse(IngestLease.tryAcquire(gone, 50))
        assertTrue(IngestLease.tryAcquire(other, 50))
    }

    @Test
    fun anAcquireStillWaitingWhenItsEngineClosesDoesNotKeepTheLease() {
        val slot = LeaseOwnerSlot()
        val gone = slot.replace()
        assertTrue(IngestLease.tryAcquire(other, 50))
        var got = true
        val waiting = Thread { got = IngestLease.tryAcquire(gone, 2_000) }
        waiting.start()
        Thread.sleep(50)
        slot.release()
        // Closing a waiter frees nothing the live holder has.
        assertFalse(IngestLease.tryAcquire(Any(), 20))
        IngestLease.release(other)
        waiting.join()
        assertFalse(got)
        assertTrue(IngestLease.tryAcquire(other, 50))
    }
}
