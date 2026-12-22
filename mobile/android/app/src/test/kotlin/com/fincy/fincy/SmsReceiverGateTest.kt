package com.fincy.fincy

import com.fincy.fincy.background.mayReadInBackground
import com.fincy.fincy.background.shouldKick
import com.fincy.fincy.gate.IngestGate
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SmsReceiverGateTest {
    private fun open() = IngestGate().apply { apply("^[A-Za-z]{2}-[A-Za-z]+$", "(?:₹|rs\\.?)\\s*\\d", listOf("\\botp\\b")) }

    @Test
    fun bankSenderWithRupeeAmountKicks() {
        assertTrue(shouldKick("VM-HDFCBK", "Rs. 250 debited from your account", open()))
    }

    @Test
    fun phoneNumberSenderDoesNot() {
        assertFalse(shouldKick("+919876543210", "Rs. 250 debited", open()))
    }

    @Test
    fun otpBodyDoesNot() {
        assertFalse(shouldKick("VM-HDFCBK", "Your OTP is 123456. Rs. 250 payment", open()))
    }

    @Test
    fun closedGateDoesNot() {
        assertFalse(shouldKick("VM-HDFCBK", "Rs. 250 debited", IngestGate()))
    }

    @Test
    fun nullSenderDoesNot() {
        assertFalse(shouldKick(null, "Rs. 250 debited", open()))
    }

    @Test
    fun backgroundReadNeedsTheSwitchAndSystemNotifications() {
        assertTrue(mayReadInBackground(switchOn = true, notificationsEnabled = true))
        assertFalse(mayReadInBackground(switchOn = true, notificationsEnabled = false))
        assertFalse(mayReadInBackground(switchOn = false, notificationsEnabled = true))
    }

    @Test
    fun aBlockedAlertChannelStopsBackgroundReads() {
        assertFalse(mayReadInBackground(true, true, channelImportance = 0)) // IMPORTANCE_NONE
        assertTrue(mayReadInBackground(true, true, channelImportance = 1)) // quiet, still shown
        assertTrue(mayReadInBackground(true, true, channelImportance = null)) // not made yet
    }
}
