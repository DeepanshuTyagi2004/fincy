package com.fincy.fincy

import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.inbox.ContentResolverInboxSource
import com.fincy.fincy.inbox.InboxReader
import com.fincy.fincy.inbox.InboxRows
import com.fincy.fincy.inbox.InboxSource
import com.fincy.fincy.inbox.InboxTopRow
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

    override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows {
        opened++
        val inWindow = rows.filter { it.date in fromMillis..toMillis }
        return rowsOf(inWindow.sortedBy { Math.abs(it.date - aroundMillis) }.take(limit))
    }

    override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows {
        opened++
        val matching = rows
            .filter { beforeId == null || it.id < beforeId }
            .filter { afterId == null || it.id > afterId }
            .sortedBy { if (ascending) it.id else -it.id }
            .take(limit)
        return rowsOf(matching)
    }

    override fun top(): InboxTopRow? = rows.maxByOrNull { it.id }?.let { InboxTopRow(it.id, it.date) }

    private fun rowsOf(matching: List<Row>): InboxRows {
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

            override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows =
                throw UnsupportedOperationException()

            override fun top(): InboxTopRow? = source.top()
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

            override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows =
                throw UnsupportedOperationException()

            override fun top(): InboxTopRow? = null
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

            override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows =
                query(null, null, true, limit)

            override fun top(): InboxTopRow? = null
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

            override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows =
                throw UnsupportedOperationException()

            override fun top(): InboxTopRow? = null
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

    // find: dates in ms. Rows 10, 11 and 14 are Rs 1,000 debits from HDFCBK.
    private val findRows = listOf(
        Row(10, "VM-HDFCBK-S", "Rs.1,000.00 debited from a/c XX1", 100_000),
        Row(11, "AD-HDFCBK", "INR 1000 spent on card", 100_500),
        Row(12, "AX-ICICIB", "Rs.1,000.00 debited", 100_100),
        Row(13, "AD-HDFCBK", "Rs.21,000.00 debited", 100_050),
        Row(14, "AD-HDFCBK", "Rs.1,000.00 debited", 500_000),
    )

    private fun find(
        address: String?,
        at: Long,
        window: Long,
        amount: String?,
        source: FakeSource = FakeSource(findRows),
    ) = InboxReader(source, gate()).find(address, at, window, amount)

    @Test
    fun `find matches by window, sender and amount`() {
        val sms = find("HDFCBK", 100_000, 120_000, "1,000.00")!!
        assertEquals("VM-HDFCBK-S", sms.sender)
        assertEquals("Rs.1,000.00 debited from a/c XX1", sms.body)
    }

    @Test
    fun `find normalises sender prefixes and suffixes in either direction`() {
        for (wanted in listOf("hdfcbk", "VM-HDFCBK", "AD-HDFCBK-T", "HDFCBK-S", "  jd-hdfcbk ")) {
            assertEquals(wanted, "VM-HDFCBK-S", find(wanted, 100_000, 1000, null)!!.sender)
        }
        assertNull(find("SBIINB", 100_000, 1000, null))
        assertEquals("HDFCBK", InboxReader.senderCode("vm-hdfcbk-s"))
        assertEquals("HDFCBK", InboxReader.senderCode("HDFCBK"))
    }

    @Test
    fun `find takes the nearest in time among matches`() {
        assertEquals("AD-HDFCBK", find("HDFCBK", 100_480, 120_000, "1000")!!.sender)
        assertEquals("VM-HDFCBK-S", find("HDFCBK", 100_100, 120_000, "1000")!!.sender)
        assertEquals("AX-ICICIB", find(null, 100_100, 120_000, null)!!.sender)
    }

    @Test
    fun `find matches the amount in every common format and never a longer number`() {
        for (text in listOf("1,000", "1000", "1,000.00", "Rs.1000", "INR 1,000.00", "\u20B91,000", "1000.0")) {
            assertEquals(text, "VM-HDFCBK-S", find("HDFCBK", 100_000, 1000, text)!!.sender)
        }
        // "21,000.00" is not "1,000".
        assertNull(find("HDFCBK", 100_050, 10, "1,000"))
        assertEquals("AD-HDFCBK", find("HDFCBK", 100_500, 10, "1000")!!.sender)
        assertNull(find("HDFCBK", 100_000, 1000, "999"))
        assertTrue(InboxReader.bodyHasAmount("Rs 1,00,000.50.", java.math.BigDecimal("100000.50")))
    }

    @Test
    fun `find ignores a blank sender and an unparsable amount`() {
        assertEquals("VM-HDFCBK-S", find("", 100_000, 1000, "no digits")!!.sender)
        assertEquals("VM-HDFCBK-S", find(null, 100_000, 1000, null)!!.sender)
        assertNull(InboxReader.parseAmount(null))
        assertNull(InboxReader.parseAmount("abc"))
    }

    @Test
    fun `find returns null when nothing is in the window or nothing matches`() {
        assertNull(find("HDFCBK", 300_000, 1000, null))
        assertNull(find("SBIINB", 100_000, 120_000, null))
        assertNull(find("HDFCBK", 100_000, 0, "5"))
        assertNull(InboxReader(FakeSource(emptyList()), gate()).find("HDFCBK", 1, 1000, null))
    }

    @Test
    fun `find skips a row dated outside the window that a provider returns anyway`() {
        val sloppy = object : InboxSource {
            override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows =
                throw UnsupportedOperationException()

            override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int) =
                FakeSource(findRows).query(null, null, true, 10)

            override fun top(): InboxTopRow? = null
        }
        assertNull(InboxReader(sloppy, gate()).find("HDFCBK", 300_000, 1000, "1000"))
        assertEquals("AD-HDFCBK", InboxReader(sloppy, gate()).find("HDFCBK", 500_000, 1000, "1000")!!.sender)
    }

    @Test
    fun `find caps the window at ten minutes, closes the cursor and propagates a denial`() {
        val source = FakeSource(findRows)
        // Row 14 is 700 s away: a 100 minute ask is capped to 10 minutes.
        assertNull(find("HDFCBK", 1_200_000, 6_000_000, "1000", source))
        assertEquals("AD-HDFCBK", find("HDFCBK", 1_100_000, 6_000_000, "1000", source)!!.sender)
        assertEquals(source.opened, source.closed)
        val denied = object : InboxSource {
            override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows =
                throw SecurityException("denied")

            override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows =
                throw SecurityException("denied")

            override fun top(): InboxTopRow? = throw SecurityException("denied")
        }
        try {
            InboxReader(denied, gate()).find("HDFCBK", 1, 1000, null)
            org.junit.Assert.fail("expected SecurityException")
        } catch (e: SecurityException) {
            // ContractHost maps this to not found.
        }
    }

    @Test
    fun `find reads a body only after the sender matched`() {
        val source = FakeSource(findRows)
        find("ICICIB", 100_000, 1000, null, source)
        assertEquals(setOf(12L), source.bodiesRead.toSet())
    }

    @Test
    fun `top is the highest id with its date, no text read`() {
        val source = FakeSource(listOf(Row(3, "AD-HDFCBK", "x", 3500), Row(9, "AD-HDFCBK", "y", 9500), Row(5, null, "z")))
        val top = InboxReader(source, gate()).top()!!
        assertEquals(9L, top.id)
        assertEquals(9500L, top.receivedAtMillis)
        assertTrue(source.bodiesRead.isEmpty())
    }

    @Test
    fun `top is null for an empty inbox`() {
        assertNull(InboxReader(FakeSource(emptyList()), gate()).top())
    }
}
