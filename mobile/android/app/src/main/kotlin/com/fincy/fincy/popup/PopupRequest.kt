package com.fincy.fincy.popup

import com.fincy.fincy.alerts.AlertLayout

/**
 * What a notification button asked the popup for: a payment and `split` or `change`. Read from
 * the intent's extras, which the activity is not exported for but still checks: a bad request
 * closes the popup instead of starting an engine on it.
 */
class PopupRequest private constructor(
    val txnId: Long,
    val action: String,
    private val paise: Long,
    private val payee: String,
) {
    /**
     * The Dart entrypoint's arguments: `[txnId, action]`, plus `paise` and `payee` (the header
     * the popup draws before the ledger opens) when both are known. Holds the payee's text: it
     * goes to Dart only, never to a log.
     */
    fun entrypointArgs(): List<String> =
        if (paise <= 0 || payee.isBlank()) listOf(txnId.toString(), action)
        else listOf(txnId.toString(), action, paise.toString(), payee)

    companion object {
        fun from(txnId: Long, action: String?, paise: Long = 0L, payee: String? = null): PopupRequest? {
            if (txnId <= 0) return null
            if (action != AlertLayout.ACTION_SPLIT && action != AlertLayout.ACTION_CHANGE) return null
            return PopupRequest(txnId, action, paise, payee.orEmpty())
        }
    }
}
