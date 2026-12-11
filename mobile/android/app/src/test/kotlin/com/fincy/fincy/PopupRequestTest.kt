package com.fincy.fincy

import com.fincy.fincy.popup.PopupRequest
import com.fincy.fincy.scan.LaunchRouteStore
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PopupRequestTest {
    @Test
    fun `a payment and either action become the entrypoint arguments`() {
        assertEquals(listOf("42", "split"), PopupRequest.from(42, "split")!!.entrypointArgs())
        assertEquals(listOf("7", "change"), PopupRequest.from(7, "change")!!.entrypointArgs())
    }

    @Test
    fun `a known amount and payee ride along as the third and fourth argument`() {
        assertEquals(listOf("42", "split", "120000", "Diya Gupta"), PopupRequest.from(42, "split", 120_000, "Diya Gupta")!!.entrypointArgs())
        assertEquals(listOf("7", "change", "5", "a|b: c"), PopupRequest.from(7, "change", 5, "a|b: c")!!.entrypointArgs())
    }

    @Test
    fun `a blank payee, no payee or no amount leaves two arguments`() {
        assertEquals(listOf("42", "split"), PopupRequest.from(42, "split", 120_000, "  ")!!.entrypointArgs())
        assertEquals(listOf("42", "split"), PopupRequest.from(42, "split", 120_000, null)!!.entrypointArgs())
        assertEquals(listOf("42", "split"), PopupRequest.from(42, "split", 0, "Diya")!!.entrypointArgs())
        assertEquals(listOf("42", "split"), PopupRequest.from(42, "split", -3, "Diya")!!.entrypointArgs())
    }

    @Test
    fun `no payment, a bad id or an unknown action is no request`() {
        assertNull(PopupRequest.from(-1, "split"))
        assertNull(PopupRequest.from(0, "split"))
        assertNull(PopupRequest.from(42, null))
        assertNull(PopupRequest.from(42, ""))
        assertNull(PopupRequest.from(42, "delete"))
        assertNull(PopupRequest.from(42, "SPLIT"))
        assertNotNull(PopupRequest.from(Long.MAX_VALUE, "change"))
    }

    @Test
    fun `the popup may open the app only at a payment or the paywall`() {
        assertTrue(LaunchRouteStore.accepts("/paywall"))
        assertTrue(LaunchRouteStore.accepts("/txn/42"))
        assertFalse(LaunchRouteStore.accepts("/home"))
        assertFalse(LaunchRouteStore.accepts("/settings"))
        assertFalse(LaunchRouteStore.accepts("/paywall/x"))
        assertFalse(LaunchRouteStore.accepts("/txn/"))
        assertFalse(LaunchRouteStore.accepts("/txn/4/../x"))
        assertFalse(LaunchRouteStore.accepts(""))
    }

    @Test
    fun `the launch route store takes the paywall from an extra`() {
        val s = LaunchRouteStore()
        s.capture(null, false, "/paywall")
        assertEquals("/paywall", s.consume())
        s.capture(null, false, "/paywall?x=1")
        assertNull(s.consume())
    }
}
