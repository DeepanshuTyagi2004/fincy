package com.fincy.fincy

import com.fincy.fincy.alerts.AcceptQueue
import com.fincy.fincy.alerts.AlertAcceptReceiver
import com.fincy.fincy.alerts.KeyValue
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AcceptQueueTest {
    private class MemoryKeyValue(var value: String? = null) : KeyValue {
        override fun get() = value
        override fun put(value: String?) { this.value = value }
    }

    @Test
    fun `add then takeAll returns oldest first and empties`() {
        val store = MemoryKeyValue()
        val q = AcceptQueue(store)
        q.add(7, "food")
        q.add(9, "transport")
        assertEquals(listOf(7L to "food", 9L to "transport"), q.takeAll())
        assertEquals(emptyList<Pair<Long, String>>(), q.takeAll())
        assertNull(store.value)
    }

    @Test
    fun `a later add for the same id replaces the earlier one`() {
        val q = AcceptQueue(MemoryKeyValue())
        q.add(7, "food")
        q.add(9, "transport")
        q.add(7, "shopping")
        assertEquals(listOf(9L to "transport", 7L to "shopping"), q.takeAll())
    }

    @Test
    fun `take on an empty queue is empty and writes nothing`() {
        val store = MemoryKeyValue()
        assertEquals(emptyList<Pair<Long, String>>(), AcceptQueue(store).takeAll())
        assertNull(store.value)
    }

    @Test
    fun `a blank or line-breaking category is ignored`() {
        val q = AcceptQueue(MemoryKeyValue())
        q.add(7, " ")
        q.add(8, "a\nb")
        q.add(9, "a\rb")
        assertEquals(emptyList<Pair<Long, String>>(), q.takeAll())
    }

    @Test
    fun `corrupt lines are skipped`() {
        val q = AcceptQueue(MemoryKeyValue("junk\nx:food\n5:\n7:food"))
        assertEquals(listOf(7L to "food"), q.takeAll())
    }

    @Test
    fun `a new queue over the same store sees the entries`() {
        val store = MemoryKeyValue()
        AcceptQueue(store).add(7, "food")
        assertEquals(listOf(7L to "food"), AcceptQueue(store).takeAll())
    }

    @Test
    fun `receiver accepts only a real id and a non-blank category`() {
        assertTrue(AlertAcceptReceiver.isValid(7, "food"))
        assertFalse(AlertAcceptReceiver.isValid(0, "food"))
        assertFalse(AlertAcceptReceiver.isValid(-3, "food"))
        assertFalse(AlertAcceptReceiver.isValid(7, null))
        assertFalse(AlertAcceptReceiver.isValid(7, "  "))
    }
}
