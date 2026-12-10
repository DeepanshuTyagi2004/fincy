package com.fincy.fincy.notify

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import com.fincy.fincy.background.AlertsSwitch
import com.fincy.fincy.background.GmailBackground
import com.fincy.fincy.background.Schedules
import com.fincy.fincy.gate.IngestGate

/**
 * Receives notifications once the user switches Fincy on under Notification
 * access. Only allowlisted payment apps pass, then the gate; what passes goes
 * to the app-private [NotificationQueue] and is read when the app opens.
 * Nothing here logs, and nothing leaves the phone.
 */
class FincyNotificationListener : NotificationListenerService() {
    private var intake: NotificationIntake? = null
    private val gate = IngestGate()

    override fun onListenerConnected() {
        val dir = noBackupFilesDir
        GatePolicyStore(dir).loadInto(gate)
        intake = NotificationIntake(gate, NotificationQueue(dir))
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        // Gmail only wakes the read: its extras are never touched and nothing is queued, so a
        // bank mail is read from the mailbox (the Gmail query holds the bank filter), not here.
        if (GmailWake.contains(sbn.packageName)) {
            // The cheap flag first: the notification-manager check only when Gmail is on.
            val gmailOn = GmailBackground.of(this).isOn
            if (gmailOn && GmailBackground.shouldWake(sbn.packageName, AlertsSwitch.mayRead(this), true)) {
                Schedules.kickRead(this)
            }
            return
        }
        val current = intake ?: return
        // Cheapest check first: the extras of other apps are never read.
        if (!NotificationAllowlist.allows(sbn.packageName)) return
        // The app pushes the gate patterns when it opens: if access was switched on
        // before that ever happened, pick them up as soon as they exist.
        if (!gate.isReady) GatePolicyStore(noBackupFilesDir).loadInto(gate)
        val n = sbn.notification
        if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        val extras = n.extras
        val text = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT)
        val queued = current.accept(
            sbn.key,
            sbn.packageName,
            extras.getCharSequence(Notification.EXTRA_TITLE)?.toString(),
            text?.toString(),
            sbn.postTime,
        )
        // A payment notification arrived while the app may be closed: read it in the background.
        if (queued && AlertsSwitch.mayRead(this)) Schedules.kickRead(this)
    }
}
