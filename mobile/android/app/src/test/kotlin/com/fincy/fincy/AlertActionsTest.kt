package com.fincy.fincy

import com.fincy.fincy.alerts.AlertActions
import org.junit.Assert.assertEquals
import org.junit.Test

class AlertActionsTest {
    @Test
    fun requestCodesNeverCollide() {
        val codes = (1L..50L).flatMap { id -> (0..4).map { AlertActions.requestCode(id, it) } }
        assertEquals(codes.size, codes.toSet().size)
    }
}
