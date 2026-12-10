package com.fincy.fincy

import com.fincy.fincy.background.AlertsSwitch
import com.fincy.fincy.background.ComponentToggler
import com.fincy.fincy.background.FlagStore
import com.fincy.fincy.background.GmailBackground
import com.fincy.fincy.background.PeriodicRead
import com.fincy.fincy.background.ReadCanceller
import com.fincy.fincy.background.Schedules
import com.fincy.fincy.notify.GmailWake
import com.fincy.fincy.notify.NotificationAllowlist
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class GmailBackgroundTest {
    private class Flag(var on: Boolean = false) : FlagStore {
        override fun get() = on
        override fun put(on: Boolean) { this.on = on }
    }

    private class FakePeriodic : PeriodicRead {
        val calls = mutableListOf<String>()
        override fun ensure() { calls += "ensure" }
        override fun cancel() { calls += "cancel" }
    }

    private class Fakes : ComponentToggler, ReadCanceller {
        override fun setReceiverEnabled(on: Boolean) {}
        override fun cancelRead() {}
    }

    @Test
    fun wakeSetIsGmailOnlyAndNeverTheParsedAllowlist() {
        assertEquals(setOf("com.google.android.gm"), GmailWake.packages)
        assertTrue(GmailWake.contains("com.google.android.gm"))
        assertFalse(GmailWake.contains("com.phonepe.app"))
        assertFalse(GmailWake.contains(null))
        // Never parsed or queued: not on the allowlist, which equals bundle.json.
        assertFalse(NotificationAllowlist.allows("com.google.android.gm"))
        assertTrue(GmailWake.packages.intersect(NotificationAllowlist.packages).isEmpty())
    }

    @Test
    fun wakesOnlyWhenGmailPostsAndBothFlagsAreOn() {
        val gm = "com.google.android.gm"
        for (mayRead in listOf(false, true)) {
            for (gmailOn in listOf(false, true)) {
                assertEquals(
                    "mayRead=$mayRead gmailOn=$gmailOn",
                    mayRead && gmailOn,
                    GmailBackground.shouldWake(gm, mayRead, gmailOn),
                )
                assertFalse(GmailBackground.shouldWake("com.phonepe.app", mayRead, gmailOn))
                assertFalse(GmailBackground.shouldWake(null, mayRead, gmailOn))
            }
        }
    }

    @Test
    fun gmailOnWithAlertsOnQueuesThePeriodicJob() {
        val p = FakePeriodic()
        val g = GmailBackground(Flag(true), Flag(false), p)
        g.set(true)
        assertTrue(g.isOn)
        assertTrue(g.effective)
        assertEquals(listOf("ensure"), p.calls)
    }

    @Test
    fun gmailOffCancelsThePeriodicJob() {
        val p = FakePeriodic()
        val g = GmailBackground(Flag(true), Flag(true), p)
        g.set(false)
        assertFalse(g.isOn)
        assertEquals(listOf("cancel"), p.calls)
    }

    @Test
    fun gmailOnWhileAlertsOffDoesNotQueueTheJob() {
        val p = FakePeriodic()
        val g = GmailBackground(Flag(false), Flag(false), p)
        g.set(true)
        assertFalse(g.effective)
        assertEquals(listOf("cancel"), p.calls)
    }

    @Test
    fun alertsOffCancelsAndAlertsOnWithGmailQueuesThePeriodicJob() {
        val f = Fakes()
        val alerts = Flag()
        val p = FakePeriodic()
        val s = AlertsSwitch(f, alerts, f, GmailBackground(alerts, Flag(true), p))
        s.set(true)
        s.set(false)
        assertEquals(listOf("ensure", "cancel"), p.calls)
    }

    @Test
    fun alertsOnWithGmailOffNeverQueuesTheJob() {
        val f = Fakes()
        val alerts = Flag()
        val p = FakePeriodic()
        AlertsSwitch(f, alerts, f, GmailBackground(alerts, Flag(false), p)).set(true)
        assertEquals(listOf("cancel"), p.calls)
    }

    @Test
    fun periodicJobConstants() {
        assertEquals(15L, Schedules.PERIODIC_MINUTES)
        assertTrue(Schedules.PERIODIC_NAME != Schedules.UNIQUE_NAME)
    }
}
