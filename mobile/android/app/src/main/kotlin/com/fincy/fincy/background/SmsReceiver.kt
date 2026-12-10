package com.fincy.fincy.background

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.notify.GatePolicyStore

/** True when a message is worth a background read. Pure, so the JVM can test it. */
fun shouldKick(sender: String?, body: String, gate: IngestGate): Boolean = gate.admits(sender, body)

/**
 * Whether background reading may start: the switch is on and the system still lets Fincy
 * post notifications (a revoked permission would make the read pointless).
 */
fun mayReadInBackground(switchOn: Boolean, notificationsEnabled: Boolean): Boolean =
    switchOn && notificationsEnabled

/**
 * Wakes the background read when a bank SMS arrives (RECEIVE_SMS). The text is checked in
 * memory by the gate and dropped: it is never stored, logged or passed on. The read itself
 * goes through the inbox, like any other.
 */
class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        if (!AlertsSwitch.mayRead(context)) return
        val gate = IngestGate()
        if (!GatePolicyStore(context.noBackupFilesDir).loadInto(gate)) return
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
        if (parts.isEmpty()) return
        val sender = parts[0].originatingAddress
        val body = parts.joinToString("") { it.messageBody.orEmpty() }
        if (shouldKick(sender, body, gate)) Schedules.kickRead(context)
    }
}
