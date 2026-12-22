package com.fincy.fincy.notify

import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.live.LiveSignals
import java.io.File
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * Decides whether a posted notification is queued: the app must be on the
 * [NotificationAllowlist] (checked before the text is touched), then the same
 * [IngestGate] body rules as SMS apply (a rupee amount, not an OTP). The
 * sender rule is for SMS only. A closed gate admits nothing.
 */
class NotificationIntake(
    private val gate: IngestGate,
    private val queue: NotificationQueue,
) {
    fun accept(key: String, packageName: String?, title: String?, text: String?, postedAtMillis: Long): Boolean {
        if (!NotificationAllowlist.allows(packageName)) return false
        val t = title.orEmpty()
        val x = text.orEmpty()
        if (!gate.admitsBody("$t\n$x")) return false
        if (!queue.add(QueuedNotification(key, packageName!!, t, x, postedAtMillis))) return false
        LiveSignals.notificationQueued()
        return true
    }
}

/**
 * The gate patterns the app last pushed, kept in app-private storage so the
 * listener service can gate notifications while the app is closed. Patterns
 * are configuration, not message text.
 */
class GatePolicyStore(dir: File) {
    private val file = File(dir, FILE_NAME)

    fun save(senderPattern: String, currencyPattern: String, credentialPatterns: List<String>) {
        file.writeText(
            JSONObject()
                .put("s", senderPattern)
                .put("c", currencyPattern)
                .put("o", JSONArray(credentialPatterns))
                .toString(),
        )
    }

    /** Applies the stored policy to [gate]; false (gate stays closed) if none or unreadable. */
    fun loadInto(gate: IngestGate): Boolean {
        if (!file.exists()) return false
        return try {
            val o = JSONObject(file.readText())
            val creds = o.getJSONArray("o")
            gate.apply(o.getString("s"), o.getString("c"), (0 until creds.length()).map { creds.getString(it) })
            true
        } catch (e: JSONException) {
            false
        } catch (e: IllegalArgumentException) {
            false
        }
    }

    companion object {
        const val FILE_NAME = "gate_policy.json"
    }
}
