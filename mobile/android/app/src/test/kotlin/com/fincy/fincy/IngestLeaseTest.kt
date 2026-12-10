package com.fincy.fincy

import com.fincy.fincy.background.IngestLease
import org.junit.After
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class IngestLeaseTest {
    @After
    fun reset() = IngestLease.release()

    @Test
    fun secondAcquireTimesOutWhileHeld() {
        assertTrue(IngestLease.tryAcquire(50))
        val t0 = System.nanoTime()
        assertFalse(IngestLease.tryAcquire(80))
        assertTrue((System.nanoTime() - t0) / 1_000_000 >= 70)
    }

    @Test
    fun releaseLetsTheNextOneIn() {
        assertTrue(IngestLease.tryAcquire(50))
        IngestLease.release()
        assertTrue(IngestLease.tryAcquire(50))
    }

    @Test
    fun releaseFromAnotherThreadWorksAndExtraReleaseDoesNotMintPermits() {
        assertTrue(IngestLease.tryAcquire(50))
        Thread { IngestLease.release() }.apply { start(); join() }
        IngestLease.release()
        assertTrue(IngestLease.tryAcquire(50))
        assertFalse(IngestLease.tryAcquire(20))
    }

    @Test
    fun waiterGetsItAfterRelease() {
        assertTrue(IngestLease.tryAcquire(50))
        var got = false
        val t = Thread { got = IngestLease.tryAcquire(2_000) }
        t.start()
        Thread.sleep(50)
        IngestLease.release()
        t.join()
        assertTrue(got)
    }
}
