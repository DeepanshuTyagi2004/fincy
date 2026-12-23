package com.fincy.fincy

import com.fincy.fincy.background.ArrivingSms
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ArrivingSmsTest {
    private val heard = 100_000L

    /** Checks made and time waited, over an inbox whose newest date is [newest] at each check. */
    private fun await(newest: (check: Int) -> Long?): Pair<Int, Long> = runBlocking {
        var checks = 0
        var waited = 0L
        ArrivingSms.await(heard, { newest(++checks) }, { waited += it })
        checks to waited
    }

    @Test
    fun `an SMS already stored is read at once`() {
        assertEquals(1 to 0L, await { heard })
    }

    @Test
    fun `waits until the SMS app has stored it`() {
        assertEquals(3 to 1_000L, await { if (it < 3) heard - 60_000 else heard + 800 })
    }

    @Test
    fun `an empty inbox counts as not stored yet`() {
        assertEquals(2 to 500L, await { if (it < 2) null else heard })
    }

    @Test
    fun `a stored row stamped just before the broadcast counts`() {
        assertEquals(1 to 0L, await { heard - 2_000 })
    }

    @Test
    fun `gives up after five seconds and reads anyway`() {
        assertEquals(10 to 5_000L, await { heard - 60_000 })
    }

    @Test
    fun `an inbox that cannot be queried is not waited for`() {
        assertEquals(1 to 0L, await { error("gone") })
    }

    @Test
    fun `an arrival is taken once`() {
        ArrivingSms.expect(heard)
        assertEquals(heard, ArrivingSms.take())
        assertNull(ArrivingSms.take())
    }
}
