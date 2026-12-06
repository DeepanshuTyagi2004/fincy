package com.fincy.fincy

import com.fincy.fincy.contract.ContractHost
import com.fincy.fincy.contract.FlutterError
import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.inbox.InboxReader
import com.fincy.fincy.inbox.InboxRows
import com.fincy.fincy.inbox.InboxSource
import com.fincy.fincy.permission.PermissionState
import com.fincy.fincy.permission.SmsPermissionPort
import org.junit.Assert.assertEquals
import org.junit.Assert.fail
import org.junit.Test

class ContractHostTest {
    private val source = object : InboxSource {
        override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows =
            object : InboxRows {
                private var done = false
                override fun moveToNext() = !done.also { done = true }
                override fun id() = 1L
                override fun address() = "AD-HDFCBK"
                override fun body() = "Rs.250.00 debited from a/c XX1234"
                override fun date() = 1000L
                override fun close() {}
            }
    }

    private val permissions = object : SmsPermissionPort {
        override fun state() = PermissionState.GRANTED
        override fun request(done: (PermissionState) -> Unit) = done(PermissionState.GRANTED)
        override fun openAppSettings() {}
    }

    private fun errorCode(read: () -> Unit): String {
        try {
            read()
        } catch (e: FlutterError) {
            return e.code
        }
        fail("expected a FlutterError")
        return ""
    }

    @Test
    fun `a read before a policy is applied fails instead of returning an empty page`() {
        val host = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions)
        assertEquals("gate-not-applied", errorCode { host.inboxPageBefore(null, 10) })
        assertEquals("gate-not-applied", errorCode { host.inboxPageAfter(0, 10) })
    }

    @Test
    fun `a read after a policy is applied returns the page`() {
        val gate = IngestGate()
        val p = TestBundle.policy()
        gate.apply(p.senderPattern, p.currencyPattern, p.credentialPatterns)
        val host = ContractHost(gate, InboxReader(source, gate), permissions)
        assertEquals(1, host.inboxPageBefore(null, 10).admitted.size)
    }

    @Test
    fun `excluding from backup is a no-op on Android`() {
        val host = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions)
        host.excludeFromBackup("/data/does/not/matter")
    }
}
