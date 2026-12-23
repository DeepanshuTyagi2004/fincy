package com.fincy.fincy

import com.fincy.fincy.notify.NotificationQueue
import com.fincy.fincy.notify.QueuedNotification
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class NotificationQueueTest {
    @get:Rule
    val tmp = TemporaryFolder()

    private fun n(i: Int, text: String = "Paid Rs.$i to Shop\nline \"two\"") =
        QueuedNotification("key$i", "com.phonepe.app", "Title $i", text, 1_000L + i)

    @Test
    fun `queue caps at 500 dropping oldest`() {
        val q = NotificationQueue(tmp.root)
        for (i in 1..505) q.add(n(i))
        assertEquals(500, q.size())
        val all = q.peek(1000)
        assertEquals(500, all.size)
        assertEquals("key6", all.first().key)
        assertEquals("key505", all.last().key)
    }

    @Test
    fun `queue survives restart`() {
        NotificationQueue(tmp.root).add(n(1))
        val back = NotificationQueue(tmp.root).peek(10)
        assertEquals(listOf(n(1)), back)
    }

    @Test
    fun `peek does not delete`() {
        val q = NotificationQueue(tmp.root)
        for (i in 1..5) q.add(n(i))
        assertEquals(listOf("key1", "key2"), q.peek(2).map { it.key })
        assertEquals(5, q.size())
        assertEquals(listOf("key1", "key2"), NotificationQueue(tmp.root).peek(2).map { it.key })
    }

    @Test
    fun `ack deletes only given keys`() {
        val q = NotificationQueue(tmp.root)
        for (i in 1..5) q.add(n(i))
        q.ack(listOf(n(1).id, n(3).id))
        assertEquals(listOf("key2", "key4", "key5"), NotificationQueue(tmp.root).peek(10).map { it.key })
        q.ack(listOf(n(2).id, n(4).id, n(5).id))
        assertEquals(0, q.size())
    }

    @Test
    fun `ack of unknown key is ignored`() {
        val q = NotificationQueue(tmp.root)
        q.add(n(1))
        q.ack(listOf("nope"))
        q.ack(emptyList())
        assertEquals(1, q.size())
    }

    @Test
    fun `a later notification under the same key survives the ack of the earlier one`() {
        val q = NotificationQueue(tmp.root)
        q.add(n(1, "Paid Rs.10"))
        val read = q.peek(10)
        q.add(n(1, "Paid Rs.20").copy(postedAtMillis = 2_000L))
        q.ack(read.map { it.id })
        assertEquals(listOf("Paid Rs.20"), q.peek(10).map { it.text })
    }

    @Test
    fun `a line queued by the previous version has a stable id and can be acked`() {
        File(tmp.root, NotificationQueue.FILE_NAME)
            .writeText("""{"k":"old","p":"com.phonepe.app","t":"T","x":"Paid Rs.5","a":7}""" + "\n")
        val q = NotificationQueue(tmp.root)
        val id = q.peek(10).single().id
        assertEquals(id, NotificationQueue(tmp.root).peek(10).single().id)
        q.ack(listOf(id))
        assertEquals(0, q.size())
    }

    // A reconnect of the listener reads what is still showing: it is queued once.
    @Test
    fun `the same notification added again is not queued twice`() {
        val q = NotificationQueue(tmp.root)
        assertTrue(q.add(n(1)))
        assertFalse(q.add(n(1)))
        assertTrue(q.add(n(1).copy(postedAtMillis = 9_000L)))
        assertEquals(2, q.size())
    }

    @Test
    fun `clear empties the queue`() {
        val q = NotificationQueue(tmp.root)
        q.add(n(1))
        q.clear()
        assertEquals(0, NotificationQueue(tmp.root).size())
    }

    @Test
    fun `add and ack from two instances on threads lose and resurrect nothing`() {
        val adder = NotificationQueue(tmp.root)
        val acker = NotificationQueue(tmp.root)
        for (i in 1..100) adder.add(n(i))
        val addThread = Thread { for (i in 101..200) adder.add(n(i)) }
        val ackThread = Thread { for (i in 1..100) acker.ack(listOf(n(i).id)) }
        addThread.start(); ackThread.start()
        addThread.join(); ackThread.join()
        assertEquals((101..200).map { "key$it" }, NotificationQueue(tmp.root).peek(1000).map { it.key })
    }

    @Test
    fun `a corrupt line is skipped`() {
        val q = NotificationQueue(tmp.root)
        q.add(n(1))
        File(tmp.root, NotificationQueue.FILE_NAME).appendText("not json\n")
        q.add(n(2))
        assertEquals(listOf("key1", "key2"), q.peek(10).map { it.key })
    }

    @Test
    fun `peek of a non-positive limit returns nothing`() {
        val q = NotificationQueue(tmp.root)
        q.add(n(1))
        assertTrue(q.peek(0).isEmpty())
        assertEquals(1, q.size())
    }

    @Test
    fun `toString never prints the text`() {
        val s = n(1, "secret body").toString()
        assertFalse(s.contains("secret"))
        assertFalse(s.contains("Title"))
    }
}
