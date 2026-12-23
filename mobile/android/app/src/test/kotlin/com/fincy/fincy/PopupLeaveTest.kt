package com.fincy.fincy

import com.fincy.fincy.popup.PopupLeave
import java.io.File
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PopupLeaveTest {
    private val leave = PopupLeave()

    @Test
    fun `the manifest does not let the system finish the popup under a picker`() {
        val popup = File("src/main/AndroidManifest.xml").readText()
            .substringAfter(".popup.PopupActivity").substringBefore("/>")
        assertFalse(popup.contains("android:noHistory"))
    }

    @Test
    fun `leaving the popup closes it`() {
        assertTrue(leave.closeOnStop(changingConfigurations = false))
    }

    @Test
    fun `a rotation does not close it`() {
        assertFalse(leave.closeOnStop(changingConfigurations = true))
    }

    @Test
    fun `a picker the popup opened does not close it`() {
        leave.started(requestCode = 2)
        assertFalse(leave.closeOnStop(changingConfigurations = false))
    }

    @Test
    fun `after the picker returns, leaving closes it again`() {
        leave.started(requestCode = 2)
        leave.returned()
        assertTrue(leave.closeOnStop(changingConfigurations = false))
    }

    @Test
    fun `another app opened without a result closes it`() {
        leave.started(requestCode = -1)
        assertTrue(leave.closeOnStop(changingConfigurations = false))
    }
}
