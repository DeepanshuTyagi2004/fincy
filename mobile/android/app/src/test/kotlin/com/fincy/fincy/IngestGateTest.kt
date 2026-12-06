package com.fincy.fincy

import com.fincy.fincy.gate.IngestGate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class IngestGateTest {
    private fun openGate(): IngestGate {
        val p = TestBundle.policy()
        return IngestGate().also { it.apply(p.senderPattern, p.currencyPattern, p.credentialPatterns) }
    }

    @Test
    fun `fails closed before a policy is applied`() {
        val gate = IngestGate()
        assertFalse(gate.isReady)
        assertFalse(gate.admitsSender("AD-HDFCBK"))
        assertFalse(gate.admits("AD-HDFCBK", "Rs.250.00 debited from a/c XX1234"))
    }

    @Test
    fun `fixtures agree with the Dart gate`() {
        val gate = openGate()
        val fixtures = TestBundle.fixtures()
        assertTrue(fixtures.size >= 10)
        for (f in fixtures) {
            assertEquals("fixture: ${f.name}", f.admit, gate.admits(f.sender, f.body))
        }
    }

    @Test
    fun `bundle patterns compile in Java`() {
        // apply() throws on a pattern Java cannot compile; no silent divergence.
        openGate()
    }

    @Test
    fun `a sender that fails the rule is never given a body`() {
        val gate = openGate()
        assertFalse(gate.admitsSender("+919999900000"))
        assertFalse(gate.admitsSender("9999900000"))
        assertFalse(gate.admitsSender(null))
        assertFalse(gate.admitsSender(""))
        assertTrue(gate.admitsSender("AD-HDFCBK"))
    }

    @Test
    fun `an invalid pattern throws and leaves the gate closed`() {
        val p = TestBundle.policy()
        val gate = IngestGate()
        gate.apply(p.senderPattern, p.currencyPattern, p.credentialPatterns)
        try {
            gate.apply("(", p.currencyPattern, p.credentialPatterns)
            fail("expected an exception")
        } catch (e: IllegalArgumentException) {
            // expected
        }
        assertFalse(gate.admits("AD-HDFCBK", "Rs.250.00 debited from a/c XX1234"))
    }

    @Test
    fun `matching is case insensitive and spans lines`() {
        val gate = openGate()
        assertTrue(gate.admits("ad-hdfcbk", "RS.250 debited\nfrom a/c"))
        assertFalse(gate.admits("AD-HDFCBK", "your OTP is\n123456"))
        assertFalse(gate.admits("AD-HDFCBK", "123456 IS YOUR OTP for Rs 5"))
    }
}
