package com.fincy.fincy

import com.fincy.fincy.notify.NotificationAllowlist
import java.io.File
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NotificationAllowlistTest {
    @Test
    fun `allowlist rejects sms apps and unknown packages`() {
        assertFalse(NotificationAllowlist.allows("com.google.android.apps.messaging"))
        assertFalse(NotificationAllowlist.allows("com.android.mms"))
        assertFalse(NotificationAllowlist.allows("com.samsung.android.messaging"))
        assertFalse(NotificationAllowlist.allows("com.whatsapp"))
        assertFalse(NotificationAllowlist.allows(null))
        assertFalse(NotificationAllowlist.allows(""))
        assertTrue(NotificationAllowlist.allows("com.phonepe.app"))
    }

    @Test
    fun `allowlist matches the parser bundle exactly`() {
        val apps = JSONObject(File("../../assets/parser/bundle.json").readText())
            .getJSONArray("notificationApps")
        val bundle = (0 until apps.length()).map { apps.getJSONObject(it).getString("package") }.toSet()
        assertEquals(bundle, NotificationAllowlist.packages)
        assertEquals(12, bundle.size)
    }

    @Test
    fun `no allowlisted package is an sms app`() {
        val sms = listOf("messaging", "mms", "sms", "messages")
        for (p in NotificationAllowlist.packages) {
            assertTrue(p, sms.none { p.lowercase().contains(it) })
        }
    }
}
