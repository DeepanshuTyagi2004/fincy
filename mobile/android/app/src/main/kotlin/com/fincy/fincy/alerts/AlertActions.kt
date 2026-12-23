package com.fincy.fincy.alerts

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import com.fincy.fincy.MainActivity
import com.fincy.fincy.scan.LaunchRouteStore

/** The PendingIntents behind a payment notification: body tap, Yes, Split, Change, swipe. */
object AlertActions {
    const val POPUP_CLASS = "com.fincy.fincy.popup.PopupActivity"
    const val ACCEPT_RECEIVER_CLASS = "com.fincy.fincy.alerts.AlertAcceptReceiver"
    const val EXTRA_TXN_ID = "txnId"
    const val EXTRA_ACTION = "action"
    const val EXTRA_PAISE = "paise"
    const val EXTRA_PAYEE = "payee"
    const val EXTRA_CATEGORY = "category"
    const val EXTRA_VIA = "via"
    const val VIA_SWIPE = "swipe"
    const val EXTRA_CLEAR_AT = "clearAt"

    /** Negative: a payment's codes (its ledger id times five, plus a slot) never are. */
    private const val BALANCE_REQUEST_CODE = -1

    private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT

    /** Opens the app on the payment's detail page, through the launch-route store. */
    fun body(context: Context, txnId: Long): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .putExtra(LaunchRouteStore.ROUTE_EXTRA, "/txn/$txnId")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(context, requestCode(txnId, 0), intent, FLAGS)
    }

    /** Opens the app at [route] (the balance-check notice), through the launch-route store. */
    fun route(context: Context, route: String): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .putExtra(LaunchRouteStore.ROUTE_EXTRA, route)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(context, BALANCE_REQUEST_CODE, intent, FLAGS)
    }

    /**
     * Opens the popup for [action] (`split` or `change`) on this payment. [paise] and [payee]
     * let the popup draw its header before the ledger opens; they go only into this explicit,
     * non-exported activity's extras.
     */
    fun popup(context: Context, txnId: Long, action: String, paise: Long, payee: String): PendingIntent {
        val intent = Intent()
            .setClassName(context, POPUP_CLASS)
            .putExtra(EXTRA_TXN_ID, txnId)
            .putExtra(EXTRA_ACTION, action)
            .putExtra(EXTRA_PAISE, paise)
            .putExtra(EXTRA_PAYEE, payee)
            // Clear the task: a popup left under a picker must not come back for this tap.
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        val slot = if (action == AlertLayout.ACTION_SPLIT) 1 else 2
        return PendingIntent.getActivity(context, requestCode(txnId, slot), intent, FLAGS)
    }

    /** Answers [category] without opening the app: a broadcast to the non-exported receiver. */
    fun accept(context: Context, txnId: Long, category: String): PendingIntent {
        val intent = Intent()
            .setClassName(context, ACCEPT_RECEIVER_CLASS)
            .putExtra(EXTRA_TXN_ID, txnId)
            .putExtra(EXTRA_CATEGORY, category)
        return PendingIntent.getBroadcast(context, requestCode(txnId, 3), intent, FLAGS)
    }

    /** Answers [category] when the alert is swiped away (Android 14+); the receiver checks [clearAtMillis]. */
    fun swipe(context: Context, txnId: Long, category: String, clearAtMillis: Long): PendingIntent {
        val intent = Intent()
            .setClassName(context, ACCEPT_RECEIVER_CLASS)
            .putExtra(EXTRA_TXN_ID, txnId)
            .putExtra(EXTRA_CATEGORY, category)
            .putExtra(EXTRA_VIA, VIA_SWIPE)
            .putExtra(EXTRA_CLEAR_AT, clearAtMillis)
        return PendingIntent.getBroadcast(context, requestCode(txnId, 4), intent, FLAGS)
    }

    /** Extras do not tell PendingIntents apart: each (payment, slot) needs its own code. Slots: 0 body, 1 split, 2 change, 3 accept, 4 swipe. */
    fun requestCode(txnId: Long, slot: Int): Int = (txnId * 5 + slot).toInt()
}
