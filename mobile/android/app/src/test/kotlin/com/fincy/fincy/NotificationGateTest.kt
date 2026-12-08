package com.fincy.fincy

import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.notify.GatePolicyStore
import com.fincy.fincy.notify.NotificationIntake
import com.fincy.fincy.notify.NotificationQueue
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class NotificationGateTest {
    @get:Rule
    val tmp = TemporaryFolder()

    private fun intake(open: Boolean = true): Pair<NotificationIntake, NotificationQueue> {
        val gate = IngestGate()
        if (open) {
            val p = TestBundle.policy()
            gate.apply(p.senderPattern, p.currencyPattern, p.credentialPatterns)
        }
        val q = NotificationQueue(tmp.root)
        return NotificationIntake(gate, q) to q
    }

    @Test
    fun `gate admits a payment notification`() {
        val (i, q) = intake()
        assertTrue(i.accept("k1", "com.phonepe.app", "Paid", "Paid Rs.250.00 to Cafe", 5L))
        assertEquals(1, q.size())
    }

    @Test
    fun `gate drops OTP and no-amount`() {
        val (i, q) = intake()
        assertFalse(i.accept("k1", "com.phonepe.app", "OTP", "123456 is your OTP for Rs.250.00 payment. Do not share.", 5L))
        assertFalse(i.accept("k2", "com.phonepe.app", "Hello", "Check out new offers", 5L))
        assertEquals(0, q.size())
    }

    @Test
    fun `an app outside the allowlist is dropped before the text is read`() {
        val (i, q) = intake()
        assertFalse(i.accept("k1", "com.google.android.apps.messaging", "Bank", "Rs.250.00 debited", 5L))
        assertFalse(i.accept("k2", null, "Bank", "Rs.250.00 debited", 5L))
        assertEquals(0, q.size())
    }

    @Test
    fun `a closed gate admits nothing`() {
        val (i, q) = intake(open = false)
        assertFalse(i.accept("k1", "com.phonepe.app", "Paid", "Paid Rs.250.00 to Cafe", 5L))
        assertEquals(0, q.size())
    }

    @Test
    fun `missing title or text is tolerated`() {
        val (i, q) = intake()
        assertFalse(i.accept("k1", "com.phonepe.app", null, null, 5L))
        assertTrue(i.accept("k2", "com.phonepe.app", null, "Rs.99 paid", 5L))
        assertEquals("", q.drain(10).single().title)
    }

    @Test
    fun `the policy pushed by the app is kept for the listener`() {
        val p = TestBundle.policy()
        GatePolicyStore(tmp.root).save(p.senderPattern, p.currencyPattern, p.credentialPatterns)
        val gate = IngestGate()
        assertFalse(gate.isReady)
        assertTrue(GatePolicyStore(tmp.root).loadInto(gate))
        assertTrue(gate.isReady)
        assertTrue(gate.admitsBody("Paid Rs.250.00 to Cafe"))
    }

    @Test
    fun `no stored policy or a bad one leaves the gate closed`() {
        val gate = IngestGate()
        assertFalse(GatePolicyStore(tmp.root).loadInto(gate))
        java.io.File(tmp.root, GatePolicyStore.FILE_NAME).writeText("garbage")
        assertFalse(GatePolicyStore(tmp.root).loadInto(gate))
        assertFalse(gate.isReady)
    }
}
