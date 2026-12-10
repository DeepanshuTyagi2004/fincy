package com.fincy.fincy.alerts

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.fincy.fincy.R
import com.fincy.fincy.contract.AlertBatchMsg

/** Draws [AlertLayout]s as stacked notifications. Never logs or keeps the text. */
class AndroidAlertPort(
    private val context: Context,
    private val onEnabled: (Boolean) -> Unit = {},
    private val onClosePopup: () -> Unit = {},
    private val onOpenApp: (String) -> Unit = {},
) : AlertPort {
    private val manager = NotificationManagerCompat.from(context)

    @SuppressLint("MissingPermission") // areNotificationsEnabled() covers POST_NOTIFICATIONS
    override fun post(batch: AlertBatchMsg) {
        if (!manager.areNotificationsEnabled()) return
        val layout = AlertLayout.layout(batch, System.currentTimeMillis())
        ensureChannel(batch.channelName)
        // Already past its clear time: it would never time out, so it is not posted.
        val live = layout.children.filter { it.timeoutAfterMs > 0 }
        if (live.isEmpty()) return
        for (child in live) manager.notify(child.id, build(child))
        manager.notify(layout.summary.id, build(layout.summary))
    }

    override fun cancel(txnIds: List<Long>) {
        for (id in txnIds) manager.cancel(id.toInt())
        // Last child gone: the summary goes with it.
        val left = manager.activeNotifications.any { it.id != AlertLayout.SUMMARY_ID && it.notification.channelId == CHANNEL_ID }
        if (!left) manager.cancel(AlertLayout.SUMMARY_ID)
    }

    override fun cancelAll() {
        for (n in manager.activeNotifications) if (n.notification.channelId == CHANNEL_ID) manager.cancel(n.id)
    }

    override fun setEnabled(enabled: Boolean) = onEnabled(enabled)

    override fun receiveSmsGranted(): Boolean =
        context.checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED

    override fun closePopup() = onClosePopup()

    override fun openAppAt(route: String) = onOpenApp(route)

    private fun build(spec: AlertSpec): android.app.Notification {
        val public = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(spec.publicTitle)
            .build()
        val b = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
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
            b.setContentIntent(AlertActions.body(context, spec.txnId))
            for (a in spec.actions) b.addAction(0, a.label, AlertActions.popup(context, spec.txnId, a.action))
        }
        return b.build()
    }

    private fun ensureChannel(name: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CHANNEL_ID, name, NotificationManager.IMPORTANCE_DEFAULT))
    }

    companion object {
        const val CHANNEL_ID = "payment_alerts"
    }
}
