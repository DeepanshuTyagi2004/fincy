package com.fincy.fincy

import com.fincy.fincy.live.LiveSignals
import com.fincy.fincy.live.LiveSink
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Test

class LiveSignalsTest {
    private class CountingSink : LiveSink {
        var inbox = 0
        var notifications = 0
        override fun inboxChanged() {
            inbox++
        }

        override fun notificationQueued() {
            notifications++
        }
    }

    private val sink = CountingSink()

    @After
    fun reset() = LiveSignals.detach(sink)

    @Test
    fun `signals with no sink attached are dropped`() {
        LiveSignals.inboxChanged()
        LiveSignals.notificationQueued()
        LiveSignals.attach(sink)
        assertEquals(0, sink.inbox)
        assertEquals(0, sink.notifications)
    }

    @Test
    fun `an attached sink receives both signals`() {
        LiveSignals.attach(sink)
        LiveSignals.inboxChanged()
        LiveSignals.notificationQueued()
        assertEquals(1, sink.inbox)
        assertEquals(1, sink.notifications)
    }

    @Test
    fun `after detach signals are dropped`() {
        LiveSignals.attach(sink)
        LiveSignals.detach(sink)
        LiveSignals.inboxChanged()
        LiveSignals.notificationQueued()
        assertEquals(0, sink.inbox)
        assertEquals(0, sink.notifications)
    }

    @Test
    fun `detaching a different sink leaves the current one`() {
        val other = CountingSink()
        LiveSignals.attach(sink)
        LiveSignals.detach(other)
        LiveSignals.inboxChanged()
        assertEquals(1, sink.inbox)
    }
}
