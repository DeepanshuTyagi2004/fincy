package com.fincy.fincy.contract

import com.fincy.fincy.alerts.AlertPort
import com.fincy.fincy.alerts.LeasePort
import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.inbox.InboxPage
import com.fincy.fincy.inbox.InboxReader
import com.fincy.fincy.notify.NotificationPort
import com.fincy.fincy.permission.PermissionState
import com.fincy.fincy.permission.SmsPermissionPort
import com.fincy.fincy.scan.UpiHandoff
import java.util.concurrent.Executor

/** Reads the pending scan launch route, once. */
fun interface LaunchRoutePort {
    fun consume(): String?
}

/**
 * Implements the generated [FincyHostApi]. This is the only place Pigeon DTOs
 * that carry message text ([InboxSmsMsg]) are built: they are generated as
 * `data class`es, whose `toString` would print the body, so they are created
 * here and handed straight to the codec. Nothing here logs.
 */
class ContractHost(
    private val gate: IngestGate,
    private val reader: InboxReader,
    private val permissions: SmsPermissionPort,
    private val upi: UpiHandoff,
    private val launchRoute: LaunchRoutePort,
    private val notifications: NotificationPort = NotificationPort.None,
    private val alerts: AlertPort = AlertPort.None,
    private val lease: LeasePort = LeasePort.None,
    private val background: Executor = Executor { it.run() },
    private val mainThread: Executor = Executor { it.run() },
    private val recents: (Boolean) -> Unit = {},
) : FincyHostApi {
    override fun applyGatePolicy(policy: GatePolicyWireMsg) {
        try {
            gate.apply(policy.senderPattern, policy.currencyPattern, policy.credentialPatterns)
            notifications.savePolicy(policy.senderPattern, policy.currencyPattern, policy.credentialPatterns)
        } catch (e: IllegalArgumentException) {
            throw FlutterError("bad-gate-policy", "gate pattern does not compile", null)
        }
    }

    override fun smsPermissionState(): SmsPermissionStateMsg = permissions.state().toMsg()

    override fun requestSmsPermission(callback: (Result<SmsPermissionStateMsg>) -> Unit) {
        permissions.request { callback(Result.success(it.toMsg())) }
    }

    override fun requestReceiveSms(callback: (Result<Boolean>) -> Unit) {
        permissions.requestReceiveSms { callback(Result.success(it)) }
    }

    override fun openAppSettings() = permissions.openAppSettings()

    // allowBackup is off in the manifest, so there is nothing to exclude.
    override fun excludeFromBackup(path: String) {}

    override fun listUpiApps(): List<UpiAppMsg> =
        upi.apps().map { UpiAppMsg(it.packageName, it.label, it.icon) }

    override fun openUpiPayment(uri: String, packageName: String?): OpenUpiResultMsg =
        if (upi.open(uri, packageName)) OpenUpiResultMsg.OPENED else OpenUpiResultMsg.NO_UPI_APP

    override fun notificationAccessState(): Boolean = notifications.accessEnabled()

    override fun openNotificationAccessSettings() = notifications.openAccessSettings()

    // The only other place text-carrying DTOs are built, for the same reason as
    // the inbox ones above.
    override fun peekNotifications(limit: Long): List<NotificationMsg> =
        notifications.peek(limit.coerceIn(0L, 500L).toInt()).map {
            NotificationMsg(
                id = it.id,
                key = it.key,
                packageName = it.packageName,
                title = it.title,
                text = it.text,
                postedAtMillis = it.postedAtMillis,
            )
        }

    override fun ackNotifications(ids: List<String>) = notifications.ack(ids)

    override fun clearNotifications() = notifications.clear()

    // The batch carries text: handed to the port as is, never logged here.
    override fun postPaymentAlerts(batch: AlertBatchMsg) = alerts.post(batch)

    override fun postBalanceGapAlert(msg: BalanceGapAlertMsg) = alerts.postBalanceGap(msg)

    override fun cancelBalanceGapAlert() = alerts.cancelBalanceGap()

    // Ids and category keys only: no text in the queue.
    override fun pendingAlertAccepts(): List<AlertAcceptMsg> =
        alerts.pendingAccepts().map { (id, category) -> AlertAcceptMsg(id, category) }

    override fun ackAlertAccepts(accepts: List<AlertAcceptMsg>) =
        alerts.ackAccepts(accepts.map { it.txnId to it.category })

    override fun cancelPaymentAlerts(txnIds: List<Long>) = alerts.cancel(txnIds)

    override fun cancelAllPaymentAlerts() = alerts.cancelAll()

    override fun setPaymentAlerts(enabled: Boolean) = alerts.setEnabled(enabled)

    override fun setGmailBackground(enabled: Boolean) = alerts.setGmailBackground(enabled)

    override fun receiveSmsGranted(): Boolean = alerts.receiveSmsGranted()

    // The wait can last seconds, and the holder's release needs the main thread: wait on
    // [background], answer on [mainThread] (the channel's reply thread).
    override fun acquireIngestLease(timeoutMs: Long, callback: (Result<Boolean>) -> Unit) {
        background.execute {
            val granted = lease.acquire(timeoutMs)
            mainThread.execute { callback(Result.success(granted)) }
        }
    }

    override fun releaseIngestLease() = lease.release()

    override fun backgroundReadDone() = lease.backgroundReadDone()

    override fun ledgerChangedElsewhere() = lease.ledgerChangedElsewhere()

    override fun closePopup() = alerts.closePopup()

    override fun openAppAt(route: String) = alerts.openAppAt(route)

    override fun setHideInRecents(hide: Boolean) = recents(hide)

    override fun consumeLaunchRoute(): String? = launchRoute.consume()

    override fun inboxPageBefore(beforeId: Long?, limit: Long): InboxPageMsg =
        read { reader.pageBefore(beforeId, InboxReader.clampLimit(limit)) }

    override fun inboxPageAfter(afterId: Long, limit: Long): InboxPageMsg =
        read { reader.pageAfter(afterId, InboxReader.clampLimit(limit)) }

    // Reads no text, so it does not need the gate policy; a revoked permission
    // is still reported as a code.
    override fun inboxTop(): InboxTopMsg? =
        try {
            reader.top()
        } catch (e: SecurityException) {
            throw FlutterError("permission-denied", "SMS permission is not granted", null)
        }

    override fun readSmsBody(inboxId: Long, receivedAtMillis: Long): SmsBodyMsg {
        val sms = try {
            reader.original(inboxId, receivedAtMillis)
        } catch (e: SecurityException) {
            // Permission missing: shown as "no longer in your inbox".
            null
        }
        return if (sms == null) SmsBodyMsg(found = false) else SmsBodyMsg(body = sms.body, sender = sms.sender, found = true)
    }

    override fun findSmsBody(address: String?, receivedAtMillis: Long, windowMs: Long, amountText: String?): SmsBodyMsg {
        val sms = try {
            reader.find(address, receivedAtMillis, windowMs, amountText)
        } catch (e: SecurityException) {
            null
        }
        return if (sms == null) SmsBodyMsg(found = false) else SmsBodyMsg(body = sms.body, sender = sms.sender, found = true)
    }

    private fun read(page: () -> InboxPage): InboxPageMsg {
        // Without a policy the gate admits nothing but the page still reports
        // real ids, so Dart would move its cursor past unread messages for good.
        if (!gate.isReady) throw FlutterError("gate-not-applied", "gate policy not applied", null)
        val result = try {
            page()
        } catch (e: SecurityException) {
            // Permission revoked: a code, never the exception's text.
            throw FlutterError("permission-denied", "SMS permission is not granted", null)
        }
        return InboxPageMsg(
            admitted = result.admitted.map {
                InboxSmsMsg(
                    id = it.id,
                    sender = it.sender,
                    body = it.body,
                    receivedAtMillis = it.receivedAtMillis,
                )
            },
            scanned = result.scanned.toLong(),
            lowestId = result.lowestId,
            highestId = result.highestId,
        )
    }

    private fun PermissionState.toMsg() = when (this) {
        PermissionState.GRANTED -> SmsPermissionStateMsg.GRANTED
        PermissionState.DENIED -> SmsPermissionStateMsg.DENIED
        PermissionState.PERMANENTLY_DENIED -> SmsPermissionStateMsg.PERMANENTLY_DENIED
    }
}
