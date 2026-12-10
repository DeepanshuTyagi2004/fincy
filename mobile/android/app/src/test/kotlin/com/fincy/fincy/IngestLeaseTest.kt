package com.fincy.fincy

import com.fincy.fincy.background.IngestLease
import org.junit.After
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class IngestLeaseTest {
    private val a = Any()
    private val b = Any()

    @After
    fun reset() {
        IngestLease.release(a)
        IngestLease.release(b)
    }

    @Test
    fun secondAcquireTimesOutWhileHeld() {
        assertTrue(IngestLease.tryAcquire(a, 50))
        val t0 = System.nanoTime()
        assertFalse(IngestLease.tryAcquire(b, 80))
        assertTrue((System.nanoTime() - t0) / 1_000_000 >= 70)
    }

    @Test
    fun ownerReleaseLetsTheNextOneIn() {
        assertTrue(IngestLease.tryAcquire(a, 50))
        IngestLease.release(a)
        assertTrue(IngestLease.tryAcquire(b, 50))
    }

    @Test
    fun nonHolderReleaseDoesNothing() {
        assertTrue(IngestLease.tryAcquire(a, 50))
        IngestLease.release(b)
        assertFalse(IngestLease.tryAcquire(b, 20))
    }

    @Test
    fun doubleReleaseDoesNotMintPermits() {
        assertTrue(IngestLease.tryAcquire(a, 50))
        IngestLease.release(a)
        IngestLease.release(a)
        assertTrue(IngestLease.tryAcquire(b, 50))
        assertFalse(IngestLease.tryAcquire(a, 20))
    }

    @Test
    fun releaseFromAnotherThreadByOwnerWorks() {
        assertTrue(IngestLease.tryAcquire(a, 50))
        Thread { IngestLease.release(a) }.apply { start(); join() }
        assertTrue(IngestLease.tryAcquire(b, 50))
    }

    @Test
    fun waiterGetsItAfterRelease() {
        assertTrue(IngestLease.tryAcquire(a, 50))
        var got = false
        val t = Thread { got = IngestLease.tryAcquire(b, 2_000) }
        t.start()
        Thread.sleep(50)
        IngestLease.release(a)
        t.join()
        assertTrue(got)
    }
}
