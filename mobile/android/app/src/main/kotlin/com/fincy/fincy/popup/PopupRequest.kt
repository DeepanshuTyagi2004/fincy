package com.fincy.fincy.popup

import com.fincy.fincy.alerts.AlertLayout

/**
 * What a notification button asked the popup for: a payment and `split` or `change`. Read from
 * the intent's extras, which the activity is not exported for but still checks: a bad request
 * closes the popup instead of starting an engine on it.
 */
class PopupRequest private constructor(val txnId: Long, val action: String) {
    /** The Dart entrypoint's arguments: `[txnId, action]`. */
    fun entrypointArgs(): List<String> = listOf(txnId.toString(), action)

    companion object {
        fun from(txnId: Long, action: String?): PopupRequest? {
            if (txnId <= 0) return null
            if (action != AlertLayout.ACTION_SPLIT && action != AlertLayout.ACTION_CHANGE) return null
            return PopupRequest(txnId, action)
        }
    }
}
