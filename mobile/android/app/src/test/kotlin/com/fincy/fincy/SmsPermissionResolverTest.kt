package com.fincy.fincy

import com.fincy.fincy.permission.PermissionState
import com.fincy.fincy.permission.SmsPermissionResolver
import org.junit.Assert.assertEquals
import org.junit.Test

class SmsPermissionResolverTest {
    @Test
    fun `granted wins`() {
        assertEquals(PermissionState.GRANTED, SmsPermissionResolver.resolve(true, true, false))
    }

    @Test
    fun `never asked is plain denied`() {
        assertEquals(PermissionState.DENIED, SmsPermissionResolver.resolve(false, false, false))
    }

    @Test
    fun `asked and the system would still explain is denied`() {
        assertEquals(PermissionState.DENIED, SmsPermissionResolver.resolve(false, true, true))
    }

    @Test
    fun `asked and the system will not ask again is permanently denied`() {
        assertEquals(PermissionState.PERMANENTLY_DENIED, SmsPermissionResolver.resolve(false, true, false))
    }
}
