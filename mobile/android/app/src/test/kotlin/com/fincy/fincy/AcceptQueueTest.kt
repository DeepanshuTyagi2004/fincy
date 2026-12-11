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
    fun `peek returns oldest first and leaves the entries queued`() {
        val q = AcceptQueue(MemoryKeyValue())
        q.add(7, "food")
        q.add(9, "transport")
        assertEquals(listOf(7L to "food", 9L to "transport"), q.peek())
        assertEquals(listOf(7L to "food", 9L to "transport"), q.peek())
    }

    @Test
    fun `ack removes only the matching entries and clears an emptied store`() {
        val store = MemoryKeyValue()
        val q = AcceptQueue(store)
        q.add(7, "food")
        q.add(9, "transport")
        q.ack(listOf(7L to "food"))
        assertEquals(listOf(9L to "transport"), q.peek())
        q.ack(listOf(9L to "transport"))
        assertEquals(emptyList<Pair<Long, String>>(), q.peek())
        assertNull(store.value)
    }

    @Test
    fun `ack keeps a newer answer with another category`() {
        val q = AcceptQueue(MemoryKeyValue())
        q.add(7, "food")
        q.add(7, "shopping")
        q.ack(listOf(7L to "food"))
        assertEquals(listOf(7L to "shopping"), q.peek())
    }

    @Test
    fun `ack of nothing or of unknown entries writes nothing`() {
        val store = MemoryKeyValue()
        val q = AcceptQueue(store)
        q.ack(emptyList())
        q.ack(listOf(1L to "food"))
        assertNull(store.value)
        q.add(7, "food")
        q.ack(listOf(8L to "food"))
        assertEquals(listOf(7L to "food"), q.peek())
    }

    @Test
    fun `a later add for the same id replaces the earlier one`() {
        val q = AcceptQueue(MemoryKeyValue())
        q.add(7, "food")
        q.add(9, "transport")
        q.add(7, "shopping")
        assertEquals(listOf(9L to "transport", 7L to "shopping"), q.peek())
    }

    @Test
    fun `a blank or line-breaking category is ignored`() {
        val q = AcceptQueue(MemoryKeyValue())
        q.add(7, " ")
        q.add(8, "a\nb")
        q.add(9, "a\rb")
        assertEquals(emptyList<Pair<Long, String>>(), q.peek())
    }

    @Test
    fun `corrupt lines are skipped`() {
        val q = AcceptQueue(MemoryKeyValue("junk\nx:food\n5:\n7:food"))
        assertEquals(listOf(7L to "food"), q.peek())
    }

    @Test
    fun `a new queue over the same store sees the entries`() {
        val store = MemoryKeyValue()
        AcceptQueue(store).add(7, "food")
        assertEquals(listOf(7L to "food"), AcceptQueue(store).peek())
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
