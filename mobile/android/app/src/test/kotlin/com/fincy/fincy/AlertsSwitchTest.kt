package com.fincy.fincy

import com.fincy.fincy.background.AlertsSwitch
import com.fincy.fincy.background.ComponentToggler
import com.fincy.fincy.background.FlagStore
import com.fincy.fincy.background.ReadCanceller
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AlertsSwitchTest {
    private class Fakes : ComponentToggler, FlagStore, ReadCanceller {
        var component: Boolean? = null
        var flag = false
        var cancels = 0
        override fun setReceiverEnabled(on: Boolean) { component = on }
        override fun get() = flag
        override fun put(on: Boolean) { flag = on }
        override fun cancelRead() { cancels++ }
    }

    @Test
    fun onEnablesComponentAndStoresFlag() {
        val f = Fakes()
        val s = AlertsSwitch(f, f, f)
        s.set(true)
        assertEquals(true, f.component)
        assertTrue(s.isOn)
        assertEquals(0, f.cancels)
    }

    @Test
    fun offDisablesComponentCancelsWorkAndClearsFlag() {
        val f = Fakes()
        val s = AlertsSwitch(f, f, f)
        s.set(true)
        s.set(false)
        assertEquals(false, f.component)
        assertFalse(s.isOn)
        assertEquals(1, f.cancels)
    }
}
