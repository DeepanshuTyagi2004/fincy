package com.fincy.fincy

import com.fincy.fincy.permission.PermissionState
import com.fincy.fincy.permission.SmsPermissionResolver
import org.junit.Assert.assertEquals
import org.junit.Test

class SmsPermissionResolverTest {
    private fun after(asks: Int, granted: Boolean = false, showRationale: Boolean = false) =
        SmsPermissionResolver.asksAfter(asks, granted, showRationale)

    @Test
    fun `granted wins`() {
        assertEquals(PermissionState.GRANTED, SmsPermissionResolver.resolve(true, 2, false))
    }

    @Test
    fun `never asked is plain denied`() {
        assertEquals(PermissionState.DENIED, SmsPermissionResolver.resolve(false, 0, false))
    }

    @Test
    fun `asked and the system would still explain is denied`() {
        assertEquals(PermissionState.DENIED, SmsPermissionResolver.resolve(false, 2, true))
    }

    // Closing the prompt without an answer looks like "never ask again": denied, no rationale.
    @Test
    fun `a prompt closed without an answer can be asked again`() {
        assertEquals(PermissionState.DENIED, SmsPermissionResolver.resolve(false, after(0), false))
    }

    @Test
    fun `a second ask with no answer is permanently denied`() {
        assertEquals(PermissionState.PERMANENTLY_DENIED, SmsPermissionResolver.resolve(false, after(after(0)), false))
    }

    @Test
    fun `refused once, then for good, is permanently denied`() {
        val refused = after(0, showRationale = true)
        assertEquals(PermissionState.DENIED, SmsPermissionResolver.resolve(false, refused, true))
        assertEquals(PermissionState.PERMANENTLY_DENIED, SmsPermissionResolver.resolve(false, after(refused), false))
    }

    @Test
    fun `allowed, then switched off in Settings, is permanently denied`() {
        assertEquals(PermissionState.PERMANENTLY_DENIED, SmsPermissionResolver.resolve(false, after(0, granted = true), false))
    }
}
