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
        val all = q.drain(1000)
        assertEquals(500, all.size)
        assertEquals("key6", all.first().key)
        assertEquals("key505", all.last().key)
    }

    @Test
    fun `queue survives restart`() {
        NotificationQueue(tmp.root).add(n(1))
        val back = NotificationQueue(tmp.root).drain(10)
        assertEquals(listOf(n(1)), back)
    }

    @Test
    fun `drain removes what it returns and keeps the rest`() {
        val q = NotificationQueue(tmp.root)
        for (i in 1..5) q.add(n(i))
        assertEquals(listOf("key1", "key2"), q.drain(2).map { it.key })
        assertEquals(3, q.size())
        assertEquals(listOf("key3", "key4", "key5"), NotificationQueue(tmp.root).drain(10).map { it.key })
        assertEquals(0, q.size())
        assertTrue(q.drain(10).isEmpty())
    }

    @Test
    fun `a corrupt line is skipped`() {
        val q = NotificationQueue(tmp.root)
        q.add(n(1))
        File(tmp.root, NotificationQueue.FILE_NAME).appendText("not json\n")
        q.add(n(2))
        assertEquals(listOf("key1", "key2"), q.drain(10).map { it.key })
    }

    @Test
    fun `drain of a non-positive limit returns nothing`() {
        val q = NotificationQueue(tmp.root)
        q.add(n(1))
        assertTrue(q.drain(0).isEmpty())
        assertEquals(1, q.size())
    }

    @Test
    fun `toString never prints the text`() {
        val s = n(1, "secret body").toString()
        assertFalse(s.contains("secret"))
        assertFalse(s.contains("Title"))
    }
}
