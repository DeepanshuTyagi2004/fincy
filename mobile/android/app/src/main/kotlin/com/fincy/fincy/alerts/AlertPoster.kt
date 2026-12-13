package com.fincy.fincy.alerts

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import android.content.pm.PackageManager
import android.os.Build
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.StyleSpan
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.fincy.fincy.R
import com.fincy.fincy.contract.AlertBatchMsg
import com.fincy.fincy.contract.BalanceGapAlertMsg

/** Draws [AlertLayout]s as stacked notifications. Never logs or keeps the text. */
class AndroidAlertPort(
    private val context: Context,
    private val onEnabled: (Boolean) -> Unit = {},
    private val onGmailBackground: (Boolean) -> Unit = {},
    private val onClosePopup: () -> Unit = {},
    private val onOpenApp: (String) -> Unit = {},
) : AlertPort {
    private val manager = NotificationManagerCompat.from(context)

    @SuppressLint("MissingPermission") // areNotificationsEnabled() covers POST_NOTIFICATIONS
    override fun post(batch: AlertBatchMsg) {
        if (!manager.areNotificationsEnabled()) return
        val layout = AlertLayout.layout(batch, System.currentTimeMillis(), Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
        ensureChannel(batch.channelName)
        // Already past its clear time: it would never time out, so it is not posted.
        if (!AlertLayout.shouldPost(layout)) return
        for (child in layout.children) manager.notify(TAG, child.id, build(child))
        // Rebuilt with the batch (count and lines follow it), but only while a child shows:
        // a summary alone would bring back a group the user swiped away.
        val active = manager.activeNotifications.count { it.tag == TAG && it.id != AlertLayout.SUMMARY_ID }
        if (AlertLayout.shouldPostSummary(layout.children.size, active)) {
            manager.notify(TAG, layout.summary.id, build(layout.summary))
        } else {
            manager.cancel(TAG, AlertLayout.SUMMARY_ID)
        }
    }

    @SuppressLint("MissingPermission") // areNotificationsEnabled() covers POST_NOTIFICATIONS
    override fun postBalanceGap(msg: BalanceGapAlertMsg) {
        if (!manager.areNotificationsEnabled()) return
        ensureChannel(msg.channelName)
        val accent = context.getColor(R.color.fincy_alert_accent)
        val public = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_fincy)
            .setColor(accent)
            .setContentTitle(msg.publicTitle)
            .build()
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_fincy)
            .setColor(accent)
            .setContentTitle(msg.title)
            .setContentText(msg.body)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(public)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setContentIntent(AlertActions.route(context, msg.route))
            .build()
        // Its own tag: cancelling the payment alerts leaves it, and a newer gap replaces it.
        manager.notify(BALANCE_TAG, BALANCE_ID, notification)
    }

    override fun cancelBalanceGap() = manager.cancel(BALANCE_TAG, BALANCE_ID)

    override fun cancel(txnIds: List<Long>) {
        for (id in txnIds) manager.cancel(TAG, id.toInt())
        // Last child gone: the summary goes with it.
        // cancel() is asynchronous: activeNotifications may still list the ones just cancelled.
        val gone = txnIds.map { it.toInt() }.toSet()
        val left = manager.activeNotifications.any { it.tag == TAG && it.id != AlertLayout.SUMMARY_ID && it.id !in gone }
        if (!left) manager.cancel(TAG, AlertLayout.SUMMARY_ID)
    }

    override fun cancelAll() {
        for (n in manager.activeNotifications) if (n.tag == TAG) manager.cancel(TAG, n.id)
    }

    override fun pendingAccepts(): List<Pair<Long, String>> = AcceptQueue.of(context).peek()

    override fun ackAccepts(done: List<Pair<Long, String>>) = AcceptQueue.of(context).ack(done)

    override fun setEnabled(enabled: Boolean) = onEnabled(enabled)

    override fun setGmailBackground(enabled: Boolean) = onGmailBackground(enabled)

    override fun receiveSmsGranted(): Boolean =
        context.checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED

    override fun closePopup() = onClosePopup()

    override fun openAppAt(route: String) = onOpenApp(route)

    private fun build(spec: AlertSpec): android.app.Notification {
        val accent = context.getColor(R.color.fincy_alert_accent)
        val public = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_fincy)
            .setColor(accent)
            .setContentTitle(spec.publicTitle)
            .build()
        val b = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_fincy)
            .setColor(accent)
            .setContentTitle(spec.title)
            .setContentText(spec.body)
            .setGroup(spec.group)
            .setGroupSummary(spec.isGroupSummary)
            .setOngoing(spec.ongoing)
            .setAutoCancel(spec.autoCancel)
            .setOnlyAlertOnce(spec.onlyAlertOnce)
            .setVisibility(if (spec.visibilityPrivate) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
            .setPublicVersion(public)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
        // The summary expires with the children, never after them.
        b.setTimeoutAfter(spec.timeoutAfterMs)
        if (spec.isGroupSummary) {
            val style = NotificationCompat.InboxStyle().setBigContentTitle(spec.title)
            for (line in spec.lines) style.addLine(line)
            b.setStyle(style)
        } else {
            b.setStyle(NotificationCompat.BigTextStyle().bigText(expanded(spec, accent)))
            b.setWhen(spec.whenMillis).setShowWhen(true)
            if (spec.subText.isNotEmpty()) b.setSubText(spec.subText)
            b.setLargeIcon(badge(spec.badgeLetter, spec.badgeArgb))
            b.setContentIntent(AlertActions.body(context, spec.txnId))
            spec.dismissAccept?.let { b.setDeleteIntent(AlertActions.swipe(context, spec.txnId, it, spec.clearAtMillis)) }
            for (a in spec.actions) {
                val intent = if (a.action == AlertLayout.ACTION_ACCEPT) {
                    AlertActions.accept(context, spec.txnId, a.category.orEmpty())
                } else {
                    AlertActions.popup(context, spec.txnId, a.action, spec.amountPaise, spec.payee)
                }
                val action = NotificationCompat.Action.Builder(0, a.label, intent)
                // Yes writes a category: not from a locked screen without an unlock.
                action.setAuthenticationRequired(a.action == AlertLayout.ACTION_ACCEPT)
                b.addAction(action.build())
            }
        }
        return b.build()
    }

    /**
     * The expanded text: the body, then the swipe hint on its own line in the accent colour and
     * bold, so it reads as a cue rather than part of the message (#174). Android may adjust the
     * colour for contrast.
     */
    private fun expanded(spec: AlertSpec, accent: Int): CharSequence {
        if (spec.hint.isEmpty()) return spec.body
        val text = SpannableStringBuilder(spec.body).append('\n')
        val start = text.length
        text.append(spec.hint)
        text.setSpan(ForegroundColorSpan(accent), start, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        text.setSpan(StyleSpan(Typeface.BOLD), start, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        return text
    }

    /** A circle in [argb] with [letter] centred in white bold. Drawn here, never stored. */
    private fun badge(letter: String, argb: Int): Bitmap {
        val bitmap = Bitmap.createBitmap(BADGE_PX, BADGE_PX, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val half = BADGE_PX / 2f
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.color = argb
        canvas.drawCircle(half, half, half, paint)
        paint.color = Color.WHITE
        paint.typeface = Typeface.DEFAULT_BOLD
        paint.textAlign = Paint.Align.CENTER
        paint.textSize = BADGE_PX * BADGE_TEXT_RATIO
        // Centre on the glyphs' own height, not the font's line.
        val bounds = Rect()
        paint.getTextBounds(letter, 0, letter.length, bounds)
        canvas.drawText(letter, half, half - bounds.exactCenterY(), paint)
        return bitmap
    }

    private fun ensureChannel(name: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CHANNEL_ID, name, NotificationManager.IMPORTANCE_DEFAULT))
    }

    companion object {
        const val CHANNEL_ID = "payment_alerts"

        /** Keeps a payment's id (its ledger id) apart from other notifications' ids, such as the worker's. */
        const val TAG = "pay"

        private const val BALANCE_TAG = "balance"
        private const val BALANCE_ID = 1

        private const val BADGE_PX = 96
        private const val BADGE_TEXT_RATIO = 0.5f
    }
}
