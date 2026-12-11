package com.fincy.fincy.alerts

import com.fincy.fincy.contract.AlertBatchMsg

/**
 * What the contract host needs to show payment notifications and the popup.
 * The batch carries text: implementations never log it or keep it past posting.
 */
interface AlertPort {
    /** Posts the batch's alerts as new children and (re)posts the group summary. */
    fun post(batch: AlertBatchMsg)

    /** Cancels the notifications for these ledger ids; the summary goes with the last child. */
    fun cancel(txnIds: List<Long>)

    fun cancelAll()

    /** The Yes taps queued since the last call (ledger id, category key), oldest first; clears them. */
    fun takeAccepts(): List<Pair<Long, String>>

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
        override fun cancel(txnIds: List<Long>) {}
        override fun cancelAll() {}
        override fun takeAccepts() = emptyList<Pair<Long, String>>()
        override fun setEnabled(enabled: Boolean) {}
        override fun setGmailBackground(enabled: Boolean) {}
        override fun receiveSmsGranted() = false
        override fun closePopup() {}
        override fun openAppAt(route: String) {}
    }
}
