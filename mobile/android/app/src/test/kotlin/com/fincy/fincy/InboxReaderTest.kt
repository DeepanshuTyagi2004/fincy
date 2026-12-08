package com.fincy.fincy

import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.inbox.ContentResolverInboxSource
import com.fincy.fincy.inbox.InboxReader
import com.fincy.fincy.inbox.InboxRows
import com.fincy.fincy.inbox.InboxSource
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private class Row(val id: Long, val sender: String?, val body: String, val date: Long = id * 1000)

private class FakeSource(private val rows: List<Row>) : InboxSource {
    val bodiesRead = mutableListOf<Long>()
    var opened = 0
    var closed = 0

    override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows {
        opened++
        val matching = rows
            .filter { beforeId == null || it.id < beforeId }
            .filter { afterId == null || it.id > afterId }
            .sortedBy { if (ascending) it.id else -it.id }
            .take(limit)
        return object : InboxRows {
            private var i = -1
            private lateinit var current: Row
            override fun moveToNext(): Boolean {
                if (i + 1 >= matching.size) return false
                current = matching[++i]
                return true
            }
            override fun id() = current.id
            override fun address() = current.sender
            override fun body(): String {
                bodiesRead += current.id
                return current.body
            }
            override fun date() = current.date
            override fun close() { closed++ }
        }
    }
}

class InboxReaderTest {
    private val debit = "Rs.250.00 debited from a/c XX1234"

    private fun gate(): IngestGate {
        val p = TestBundle.policy()
        return IngestGate().also { it.apply(p.senderPattern, p.currencyPattern, p.credentialPatterns) }
    }

    // ids 1..6: 2, 4 and 6 are admitted bank debits.
    private val rows = listOf(
        Row(1, "+919999900000", "Rs 500 for dinner"),
        Row(2, "AD-HDFCBK", debit),
        Row(3, "AD-HDFCBK", "123456 is your OTP for Rs 5"),
        Row(4, "VM-SBIINB", debit),
        Row(5, "AD-HDFCBK", "Get a cashback offer"),
        Row(6, "AX-ICICIB", debit),
    )

    @Test
    fun `pageBefore walks newest first and ids cover every scanned row`() {
        val source = FakeSource(rows)
        val reader = InboxReader(source, gate())

        val first = reader.pageBefore(null, 4)
        assertEquals(4, first.scanned)
        assertEquals(listOf(6L, 4L), first.admitted.map { it.id })
        assertEquals(3L, first.lowestId)
        assertEquals(6L, first.highestId)

        val second = reader.pageBefore(first.lowestId, 4)
        assertEquals(2, second.scanned)
        assertEquals(listOf(2L), second.admitted.map { it.id })
        assertEquals(1L, second.lowestId)
        assertEquals(2L, second.highestId)
    }

    @Test
    fun `pageAfter walks oldest first`() {
        val reader = InboxReader(FakeSource(rows), gate())
        val page = reader.pageAfter(2, 3)
        assertEquals(3, page.scanned)
        assertEquals(listOf(4L), page.admitted.map { it.id })
        assertEquals(3L, page.lowestId)
        assertEquals(5L, page.highestId)
    }

    @Test
    fun `a page with nothing admitted still reports its ids`() {
        val reader = InboxReader(FakeSource(rows), gate())
        val page = reader.pageBefore(2, 10)
        assertEquals(1, page.scanned)
        assertTrue(page.admitted.isEmpty())
        assertEquals(1L, page.lowestId)
        assertEquals(1L, page.highestId)
    }

    @Test
    fun `an empty page has scanned zero and no ids`() {
        val reader = InboxReader(FakeSource(rows), gate())
        val page = reader.pageBefore(1, 10)
        assertEquals(0, page.scanned)
        assertTrue(page.admitted.isEmpty())
        assertNull(page.lowestId)
        assertNull(page.highestId)
        assertEquals(0, reader.pageAfter(6, 10).scanned)
    }

    @Test
    fun `bodies are read only for senders that pass the sender rule`() {
        val source = FakeSource(rows)
        InboxReader(source, gate()).pageBefore(null, 10)
        // Row 1 is a phone number: its body is never touched.
        assertFalse(1L in source.bodiesRead)
        assertEquals(setOf(2L, 3L, 4L, 5L, 6L), source.bodiesRead.toSet())
    }

    @Test
    fun `a closed gate admits nothing and reads no body`() {
        val source = FakeSource(rows)
        val page = InboxReader(source, IngestGate()).pageBefore(null, 10)
        assertEquals(6, page.scanned)
        assertTrue(page.admitted.isEmpty())
        assertTrue(source.bodiesRead.isEmpty())
        assertEquals(1L, page.lowestId)
        assertEquals(6L, page.highestId)
    }

    @Test
    fun `admitted messages carry sender body and time`() {
        val page = InboxReader(FakeSource(rows), gate()).pageBefore(null, 1)
        val sms = page.admitted.single()
        assertEquals("AX-ICICIB", sms.sender)
        assertEquals(debit, sms.body)
        assertEquals(6000L, sms.receivedAtMillis)
    }

    @Test
    fun `a null sender is scanned but never admitted`() {
        val reader = InboxReader(FakeSource(listOf(Row(9, null, debit))), gate())
        val page = reader.pageBefore(null, 5)
        assertEquals(1, page.scanned)
        assertTrue(page.admitted.isEmpty())
        assertEquals(9L, page.highestId)
    }

    @Test
    fun `the cursor is closed even when reading fails`() {
        val source = FakeSource(rows)
        val failing = object : InboxSource {
            override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows {
                val inner = source.query(beforeId, afterId, ascending, limit)
                return object : InboxRows by inner {
                    override fun body(): String = throw IllegalStateException("boom")
                }
            }
        }
        try {
            InboxReader(failing, gate()).pageBefore(null, 5)
        } catch (e: IllegalStateException) {
            // expected
        }
        assertEquals(1, source.closed)
    }

    @Test
    fun `the reader honours the limit even if the source returns more`() {
        val greedy = object : InboxSource {
            override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int) =
                FakeSource(rows).query(beforeId, afterId, ascending, rows.size)
        }
        assertEquals(2, InboxReader(greedy, gate()).pageBefore(null, 2).scanned)
    }

    @Test
    fun `a non-positive limit scans nothing`() {
        val source = FakeSource(rows)
        assertEquals(0, InboxReader(source, gate()).pageBefore(null, 0).scanned)
        assertEquals(0, source.opened)
    }

    @Test
    fun `iteration stops at the cap without reading the rest of the inbox`() {
        var moves = 0
        val endless = object : InboxSource {
            override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int) =
                object : InboxRows {
                    override fun moveToNext(): Boolean { moves++; return true }
                    override fun id() = moves.toLong()
                    override fun address(): String? = null
                    override fun body(): String = ""
                    override fun date() = 0L
                    override fun close() = Unit
                }
        }
        assertEquals(3, InboxReader(endless, gate()).pageBefore(null, 3).scanned)
        assertEquals(3, moves)
    }

    @Test
    fun `original returns the message when id and date match, within one second`() {
        val reader = InboxReader(FakeSource(rows), gate())
        // Row 2 is dated 2000 ms.
        assertEquals(debit, reader.original(2, 2000)!!.body)
        assertEquals("AD-HDFCBK", reader.original(2, 2000)!!.sender)
        assertEquals(debit, reader.original(2, 2999)!!.body)
        assertEquals(debit, reader.original(2, 1001)!!.body)
    }

    @Test
    fun `original is null when the id now holds a message with another date`() {
        val source = FakeSource(rows)
        val reader = InboxReader(source, gate())
        assertNull(reader.original(2, 3001))
        assertNull(reader.original(2, 999))
        assertTrue(source.bodiesRead.isEmpty())
        assertEquals(source.opened, source.closed)
    }

    @Test
    fun `original is null for a missing id, and skips rows a provider returns by mistake`() {
        assertNull(InboxReader(FakeSource(rows), gate()).original(99, 99000))
        val sloppy = object : InboxSource {
            override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int) =
                FakeSource(rows).query(null, null, true, 6)
        }
        assertEquals(debit, InboxReader(sloppy, gate()).original(4, 4000)!!.body)
    }

    @Test
    fun `original reads only the one id`() {
        val source = FakeSource(rows)
        InboxReader(source, gate()).original(4, 4000)
        assertEquals(listOf(4L), source.bodiesRead)
    }

    @Test
    fun `sort order has direction only and no limit clause`() {
        assertEquals("_id ASC", ContentResolverInboxSource.sortOrder(true))
        assertEquals("_id DESC", ContentResolverInboxSource.sortOrder(false))
    }

    @Test
    fun `page size is clamped to a sane range`() {
        assertEquals(1, InboxReader.clampLimit(-5))
        assertEquals(1, InboxReader.clampLimit(0))
        assertEquals(25, InboxReader.clampLimit(25))
        assertEquals(InboxReader.MAX_PAGE_SIZE, InboxReader.clampLimit(Long.MAX_VALUE))
    }
}
