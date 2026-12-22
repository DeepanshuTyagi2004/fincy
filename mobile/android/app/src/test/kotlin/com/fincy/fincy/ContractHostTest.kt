package com.fincy.fincy

import com.fincy.fincy.alerts.AlertPort
import com.fincy.fincy.alerts.LeasePort
import com.fincy.fincy.contract.AlertBatchMsg
import com.fincy.fincy.contract.BalanceGapAlertMsg
import com.fincy.fincy.contract.ContractHost
import com.fincy.fincy.contract.FlutterError
import com.fincy.fincy.contract.OpenUpiResultMsg
import com.fincy.fincy.contract.PaymentAlertMsg
import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.inbox.InboxReader
import com.fincy.fincy.inbox.InboxRows
import com.fincy.fincy.inbox.InboxSource
import com.fincy.fincy.inbox.InboxTopRow
import com.fincy.fincy.notify.NotificationPort
import com.fincy.fincy.notify.QueuedNotification
import com.fincy.fincy.permission.PermissionState
import com.fincy.fincy.permission.SmsPermissionPort
import com.fincy.fincy.scan.LaunchRouteStore
import com.fincy.fincy.scan.UpiAppInfo
import com.fincy.fincy.scan.UpiHandoff
import com.fincy.fincy.scan.UpiLauncher
import com.fincy.fincy.scan.UpiResolution
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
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

        override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows =
            query(null, null, true, limit)

        override fun top() = InboxTopRow(1L, 1000L)
    }

    private val permissions = object : SmsPermissionPort {
        override fun state() = PermissionState.GRANTED
        override fun request(done: (PermissionState) -> Unit) = done(PermissionState.GRANTED)
        override fun requestReceiveSms(done: (Boolean) -> Unit) = done(true)
        override fun openAppSettings() {}
    }

    private val upi = UpiHandoff(object : UpiLauncher {
        override fun resolve(uri: String) = UpiResolution.NONE
        override fun start(uri: String, chooser: Boolean) = false
        override fun startIn(uri: String, packageName: String) = false
        override fun apps() = emptyList<UpiAppInfo>()
    })
    private val route = LaunchRouteStore()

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
    fun `the recents switch reaches the activity`() {
        val told = mutableListOf<Boolean>()
        val host = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions, upi, route, recents = { told += it })
        host.setHideInRecents(true)
        host.setHideInRecents(false)
        assertEquals(listOf(true, false), told)
    }

    @Test
    fun `lease and alert calls reach their ports`() {
        val calls = mutableListOf<String>()
        val alerts = object : AlertPort {
            override fun post(batch: AlertBatchMsg) { calls += "post:${batch.alerts.size}:${batch.groupKey}" }
            override fun postBalanceGap(msg: BalanceGapAlertMsg) { calls += "gap:${msg.route}:${msg.channelName}" }
            override fun cancelBalanceGap() { calls += "cancelGap" }
            override fun cancel(txnIds: List<Long>) { calls += "cancel:$txnIds" }
            override fun cancelAll() { calls += "cancelAll" }
            override fun pendingAccepts(): List<Pair<Long, String>> { calls += "pending"; return listOf(7L to "food") }
            override fun ackAccepts(done: List<Pair<Long, String>>) { calls += "ack:$done" }
            override fun setEnabled(enabled: Boolean) { calls += "enabled:$enabled" }
            override fun setGmailBackground(enabled: Boolean) { calls += "gmail:$enabled" }
            override fun receiveSmsGranted() = true
            override fun closePopup() { calls += "closePopup" }
            override fun openAppAt(route: String) { calls += "open:$route" }
        }
        val lease = object : LeasePort {
            override fun acquire(timeoutMs: Long): Boolean { calls += "acquire:$timeoutMs"; return false }
            override fun release() { calls += "release" }
            override fun backgroundReadDone() { calls += "bgDone" }
            override fun ledgerChangedElsewhere() { calls += "ledgerChanged" }
        }
        val host = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions, upi, route, alerts = alerts, lease = lease)
        val alert = PaymentAlertMsg(txnId = 7, title = "t", body = "b", splitLabel = "s", changeLabel = "c", occurredAtMillis = 1L, subText = "", badgeLetter = "A", badgeArgb = 0L, amountPaise = 100L, payee = "P")
        host.postPaymentAlerts(AlertBatchMsg(listOf(alert), "g", "st", listOf("l"), "pub", "ch", 5L, "Swipe to accept", "Swipe to dismiss"))
        host.postBalanceGapAlert(BalanceGapAlertMsg("t", "b", "pub", "/balance-checks", "ch"))
        var accepts: List<Pair<Long, String>>? = null
        accepts = host.pendingAlertAccepts().map { a -> a.txnId to a.category }
        host.ackAlertAccepts(listOf(com.fincy.fincy.contract.AlertAcceptMsg(7L, "food")))
        host.cancelPaymentAlerts(listOf(7L))
        host.cancelAllPaymentAlerts()
        host.cancelBalanceGapAlert()
        host.setPaymentAlerts(true)
        host.setGmailBackground(true)
        assertEquals(true, host.receiveSmsGranted())
        var granted: Boolean? = null
        host.acquireIngestLease(250L) { granted = it.getOrNull() }
        host.releaseIngestLease()
        host.backgroundReadDone()
        host.ledgerChangedElsewhere()
        host.closePopup()
        host.openAppAt("/paywall")
        assertEquals(false, granted)
        assertEquals(listOf(7L to "food"), accepts)
        assertEquals(
            listOf(
                "post:1:g", "gap:/balance-checks:ch", "pending", "ack:[(7, food)]", "cancel:[7]", "cancelAll", "cancelGap", "enabled:true", "gmail:true", "acquire:250",
                "release", "bgDone", "ledgerChanged", "closePopup", "open:/paywall",
            ),
            calls,
        )
    }

    @Test
    fun `a waiting lease acquire does not block the caller and a release from another thread frees it`() {
        val lease = com.fincy.fincy.background.AndroidLeasePort(Any())
        val holder = com.fincy.fincy.background.AndroidLeasePort(Any())
        val pool = java.util.concurrent.Executors.newCachedThreadPool()
        val answered = java.util.concurrent.CountDownLatch(1)
        var granted: Boolean? = null
        val host = ContractHost(
            IngestGate(), InboxReader(source, IngestGate()), permissions, upi, route,
            lease = lease, background = pool, mainThread = { it.run() },
        )
        try {
            assertEquals(true, holder.acquire(50L))
            val t0 = System.nanoTime()
            host.acquireIngestLease(5_000L) { granted = it.getOrNull(); answered.countDown() }
            assertEquals("returns at once", true, (System.nanoTime() - t0) / 1_000_000 < 500)
            assertNull(granted)
            Thread { holder.release() }.apply { start(); join() }
            assertEquals(true, answered.await(2, java.util.concurrent.TimeUnit.SECONDS))
            assertEquals(true, granted)
        } finally {
            lease.release()
            holder.release()
            pool.shutdownNow()
        }
    }

    @Test
    fun `requestReceiveSms answers with what the permission port reports`() {
        val host = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions, upi, route)
        var granted: Boolean? = null
        host.requestReceiveSms { granted = it.getOrNull() }
        assertEquals(true, granted)
    }

    @Test
    fun `the no-op ports grant the lease and report no receive permission`() {
        val host = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions, upi, route)
        var granted: Boolean? = null
        host.acquireIngestLease(1L) { granted = it.getOrNull() }
        assertEquals(true, granted)
        assertEquals(false, host.receiveSmsGranted())
    }

    @Test
    fun `a read before a policy is applied fails instead of returning an empty page`() {
        val host = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions, upi, route)
        assertEquals("gate-not-applied", errorCode { host.inboxPageBefore(null, 10) })
        assertEquals("gate-not-applied", errorCode { host.inboxPageAfter(0, 10) })
    }

    @Test
    fun `a read after a policy is applied returns the page`() {
        val gate = IngestGate()
        val p = TestBundle.policy()
        gate.apply(p.senderPattern, p.currencyPattern, p.credentialPatterns)
        val host = ContractHost(gate, InboxReader(source, gate), permissions, upi, route)
        assertEquals(1, host.inboxPageBefore(null, 10).admitted.size)
    }

    @Test
    fun `readSmsBody finds the message by id and date, else reports not found`() {
        val host = host()
        val found = host.readSmsBody(1, 1000)
        assertEquals(true, found.found)
        assertEquals("Rs.250.00 debited from a/c XX1234", found.body)
        assertEquals("AD-HDFCBK", found.sender)
        val missing = host.readSmsBody(1, 9000)
        assertEquals(false, missing.found)
        assertNull(missing.body)
    }

    @Test
    fun `readSmsBody without the SMS permission is not found`() {
        val denied = object : InboxSource {
            override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows =
                throw SecurityException("denied")

            override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows =
                throw SecurityException("denied")

            override fun top(): InboxTopRow? = throw SecurityException("denied")
        }
        val host = ContractHost(IngestGate(), InboxReader(denied, IngestGate()), permissions, upi, route)
        assertEquals(false, host.readSmsBody(1, 1000).found)
    }

    @Test
    fun `findSmsBody finds by sender and window, else reports not found`() {
        val host = host()
        val found = host.findSmsBody("HDFCBK", 1500, 2000, "250")
        assertEquals(true, found.found)
        assertEquals("AD-HDFCBK", found.sender)
        assertEquals(false, host.findSmsBody("SBIINB", 1500, 2000, null).found)
    }

    @Test
    fun `findSmsBody without the SMS permission is not found`() {
        val denied = object : InboxSource {
            override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows =
                throw SecurityException("denied")

            override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows =
                throw SecurityException("denied")

            override fun top(): InboxTopRow? = throw SecurityException("denied")
        }
        val host = ContractHost(IngestGate(), InboxReader(denied, IngestGate()), permissions, upi, route)
        assertEquals(false, host.findSmsBody("HDFCBK", 1000, 2000, null).found)
    }

    @Test
    fun `inboxTop returns the newest row without a gate policy`() {
        val host = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions, upi, route)
        val top = host.inboxTop()!!
        assertEquals(1L, top.id)
        assertEquals(1000L, top.receivedAtMillis)
    }

    @Test
    fun `inboxTop without the SMS permission is permission-denied`() {
        val denied = object : InboxSource {
            override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows =
                throw SecurityException("denied")

            override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows =
                throw SecurityException("denied")

            override fun top(): InboxTopRow? = throw SecurityException("denied")
        }
        val host = ContractHost(IngestGate(), InboxReader(denied, IngestGate()), permissions, upi, route)
        assertEquals("permission-denied", errorCode { host.inboxTop() })
    }

    @Test
    fun `excluding from backup is a no-op on Android`() {
        val host = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions, upi, route)
        host.excludeFromBackup("/data/does/not/matter")
    }

    @Test
    fun `a payment with no UPI app reports noUpiApp and an app reports opened`() {
        assertEquals(OpenUpiResultMsg.NO_UPI_APP, host().openUpiPayment("upi://pay?pa=a@b", null))
        val started = mutableListOf<String>()
        val app = UpiHandoff(object : UpiLauncher {
            override fun resolve(uri: String) = UpiResolution.APP
            override fun start(uri: String, chooser: Boolean): Boolean { started += uri; return true }
            override fun startIn(uri: String, packageName: String) = false
            override fun apps() = listOf(
                UpiAppInfo("b.pkg", "bhim", byteArrayOf(2)),
                UpiAppInfo("a.pkg", "Zeta", byteArrayOf(1)),
            )
        })
        val h = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions, app, route)
        assertEquals(OpenUpiResultMsg.OPENED, h.openUpiPayment("upi://pay?pa=a@b", null))
        assertEquals(listOf("upi://pay?pa=a@b"), started)
        assertEquals(listOf("bhim", "Zeta"), h.listUpiApps().map { it.label })
    }

    @Test
    fun `the launch route is read once`() {
        route.capture("fincy://scan", false)
        val h = host()
        assertEquals("/scan", h.consumeLaunchRoute())
        assertNull(h.consumeLaunchRoute())
    }

    private fun host() = ContractHost(IngestGate(), InboxReader(source, IngestGate()), permissions, upi, route)

    @Test
    fun `notification methods go through the port and peek is capped and ack goes through`() {
        val saved = mutableListOf<String>()
        var opened = 0
        var asked = -1
        var acked = emptyList<String>()
        var cleared = 0
        val port = object : NotificationPort {
            override fun accessEnabled() = true
            override fun openAccessSettings() { opened++ }
            override fun peek(limit: Int): List<QueuedNotification> {
                asked = limit
                return listOf(QueuedNotification("k", "com.phonepe.app", "T", "X", 7L))
            }
            override fun ack(ids: List<String>) { acked = ids }
            override fun clear() { cleared++ }
            override fun savePolicy(senderPattern: String, currencyPattern: String, credentialPatterns: List<String>) {
                saved += senderPattern
            }
        }
        val gate = IngestGate()
        val h = ContractHost(gate, InboxReader(source, gate), permissions, upi, route, port)
        assertEquals(true, h.notificationAccessState())
        h.openNotificationAccessSettings()
        assertEquals(1, opened)
        val m = h.peekNotifications(10_000).single()
        assertEquals(500, asked)
        assertEquals(QueuedNotification("k", "com.phonepe.app", "T", "X", 7L).id, m.id)
        assertEquals(listOf("k", "com.phonepe.app", "T", "X", 7L), listOf(m.key, m.packageName, m.title, m.text, m.postedAtMillis))
        h.ackNotifications(listOf("k"))
        assertEquals(listOf("k"), acked)
        h.clearNotifications()
        assertEquals(1, cleared)
        val p = TestBundle.policy()
        h.applyGatePolicy(com.fincy.fincy.contract.GatePolicyWireMsg(p.senderPattern, p.currencyPattern, p.credentialPatterns))
        assertEquals(listOf(p.senderPattern), saved)
    }

    @Test
    fun `without a listener access is off and the queue is empty`() {
        val h = host()
        assertEquals(false, h.notificationAccessState())
        h.openNotificationAccessSettings()
        assertEquals(0, h.peekNotifications(10).size)
        h.ackNotifications(listOf("k"))
        h.clearNotifications()
    }
}
