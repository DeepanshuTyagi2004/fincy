package com.fincy.fincy.alerts

import com.fincy.fincy.contract.AlertBatchMsg
import com.fincy.fincy.contract.BalanceGapAlertMsg

/**
 * What the contract host needs to show payment notifications and the popup.
 * The batch carries text: implementations never log it or keep it past posting.
 */
interface AlertPort {
    /** Posts the batch's alerts as new children and (re)posts the group summary. */
    fun post(batch: AlertBatchMsg)

    /** Posts the one balance-check notification, replacing the one before it. */
    fun postBalanceGap(msg: BalanceGapAlertMsg)

    /** Cancels the balance-check notification (alerts switched off, data wiped). */
    fun cancelBalanceGap()

    /** Cancels the notifications for these ledger ids; the summary goes with the last child. */
    fun cancel(txnIds: List<Long>)

    fun cancelAll()

    /** The Yes taps queued and not yet acknowledged (ledger id, category key), oldest first. */
    fun pendingAccepts(): List<Pair<Long, String>>

    /** Removes the acknowledged Yes taps (same id and category). */
    fun ackAccepts(done: List<Pair<Long, String>>)

    /** The payment-alerts switch, kept for when the app is closed. */
    fun setEnabled(enabled: Boolean)

    /** Whether Gmail may wake the background read (see GmailBackground). */
    fun setGmailBackground(enabled: Boolean)

    /** Whether RECEIVE_SMS is granted. */
    fun receiveSmsGranted(): Boolean

    fun closePopup()

    fun openAppAt(route: String)

    /** No alerts wired: nothing posted, no receive permission. */
    object None : AlertPort {
        override fun post(batch: AlertBatchMsg) {}
        override fun postBalanceGap(msg: BalanceGapAlertMsg) {}
        override fun cancelBalanceGap() {}
        override fun cancel(txnIds: List<Long>) {}
        override fun cancelAll() {}
        override fun pendingAccepts() = emptyList<Pair<Long, String>>()
        override fun ackAccepts(done: List<Pair<Long, String>>) {}
        override fun setEnabled(enabled: Boolean) {}
        override fun setGmailBackground(enabled: Boolean) {}
        override fun receiveSmsGranted() = false
        override fun closePopup() {}
        override fun openAppAt(route: String) {}
    }
}
