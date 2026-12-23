package com.fincy.fincy

import com.fincy.fincy.alerts.KeyValue
import com.fincy.fincy.alerts.PendingSwipes
import com.fincy.fincy.alerts.Swipe
import com.fincy.fincy.alerts.SwipeJudge.SWIPE_HOLD_MS as H
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PendingSwipesTest {
    private class MemoryKeyValue(var value: String? = null) : KeyValue {
        override fun get() = value
        override fun put(value: String?) { this.value = value }
    }

    private val t = 100_000L

    @Test
    fun addThenSettleRoundTrips() {
        val s = PendingSwipes(MemoryKeyValue())
        s.add(Swipe(7, "food", t))
        val v = s.settle(t + H)
        assertEquals(listOf(Swipe(7, "food", t)), v.accept)
    }

    @Test
    fun settleTwiceNeverReturnsTheSameSwipe() {
        val s = PendingSwipes(MemoryKeyValue())
        s.add(Swipe(7, "food", t))
        s.settle(t + H)
        val again = s.settle(t + H + 1)
        assertTrue(again.accept.isEmpty() && again.drop.isEmpty())
    }

    @Test
    fun aSecondSwipeStillSeesTheFirstAfterItWasDecided() {
        val s = PendingSwipes(MemoryKeyValue())
        s.add(Swipe(1, "food", t))
        s.add(Swipe(2, "food", t + H / 2))
        val first = s.settle(t + H)
        assertEquals(listOf(1L), first.drop.map { it.txnId })
        assertTrue(first.accept.isEmpty())
        val second = s.settle(t + H / 2 + H)
        assertEquals(listOf(2L), second.drop.map { it.txnId })
        assertTrue(second.accept.isEmpty())
    }

    @Test
    fun oldLeftoversArePrunedAndAnEmptiedStoreIsCleared() {
        val store = MemoryKeyValue()
        val s = PendingSwipes(store)
        s.add(Swipe(7, "food", t))
        s.settle(t + H)
        s.settle(t + 2 * H + 1)
        assertNull(store.value)
    }

    @Test
    fun aLaterAddForTheSameIdReplacesTheEarlierOne() {
        val s = PendingSwipes(MemoryKeyValue())
        s.add(Swipe(7, "food", t))
        s.add(Swipe(7, "shopping", t + H + 500))
        val v = s.settle(t + 2 * H + 500)
        assertEquals(listOf(Swipe(7, "shopping", t + H + 500)), v.accept)
    }

    @Test
    fun aBadCategoryIsIgnoredAndCorruptLinesAreSkipped() {
        val s = PendingSwipes(MemoryKeyValue("junk\nx:1:1:0:food\n5:y:1:0:food\n4:1:y:0:food\n6:1:1:0:\n"))
        s.add(Swipe(7, " ", t))
        s.add(Swipe(8, "a\nb", t))
        s.add(Swipe(9, "a\rb", t))
        s.add(Swipe(10, "a:b", t))
        val v = s.settle(t + H)
        assertTrue(v.accept.isEmpty() && v.drop.isEmpty())
    }
}
