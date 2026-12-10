package com.fincy.fincy.alerts

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import com.fincy.fincy.MainActivity
import com.fincy.fincy.scan.LaunchRouteStore

/** The PendingIntents behind a payment notification: body tap, Split, Change. */
object AlertActions {
    const val POPUP_CLASS = "com.fincy.fincy.popup.PopupActivity"
    const val EXTRA_TXN_ID = "txnId"
    const val EXTRA_ACTION = "action"

    private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT

    /** Opens the app on the payment's detail page, through the launch-route store. */
    fun body(context: Context, txnId: Long): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .putExtra(LaunchRouteStore.ROUTE_EXTRA, "/txn/$txnId")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(context, requestCode(txnId, 0), intent, FLAGS)
    }

    /** Opens the popup for [action] (`split` or `change`) on this payment. */
    fun popup(context: Context, txnId: Long, action: String): PendingIntent {
        val intent = Intent()
            .setClassName(context, POPUP_CLASS)
            .putExtra(EXTRA_TXN_ID, txnId)
            .putExtra(EXTRA_ACTION, action)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val slot = if (action == AlertLayout.ACTION_SPLIT) 1 else 2
        return PendingIntent.getActivity(context, requestCode(txnId, slot), intent, FLAGS)
    }

    // Extras do not tell PendingIntents apart: each (payment, button) needs its own code.
    private fun requestCode(txnId: Long, slot: Int): Int = (txnId * 3 + slot).toInt()
}
