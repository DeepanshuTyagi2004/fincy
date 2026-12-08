package com.fincy.fincy.notify

import java.io.File
import org.json.JSONException
import org.json.JSONObject

/**
 * One queued payment-app notification. Carries message text, so [toString] is
 * redacted: nothing may print it.
 */
data class QueuedNotification(
    val key: String,
    val packageName: String,
    val title: String,
    val text: String,
    val postedAtMillis: Long,
) {
    override fun toString(): String = "QueuedNotification(redacted)"
}

/**
 * Notifications waiting for the app to open: JSON lines in an app-private
 * file under `noBackupFilesDir`. Holds only the five fields of
 * [QueuedNotification], at most [CAP] (the oldest is dropped), and an entry is
 * removed once [drain] hands it over. Nothing here logs.
 */
class NotificationQueue(dir: File) {
    private val file = File(dir, FILE_NAME)
    private val lock = Any()

    fun add(n: QueuedNotification) = synchronized(lock) {
        val all = read() + n
        write(all.takeLast(CAP))
    }

    /** Removes and returns up to [limit] entries, oldest first. */
    fun drain(limit: Int): List<QueuedNotification> = synchronized(lock) {
        if (limit <= 0) return emptyList()
        val all = read()
        write(all.drop(limit))
        all.take(limit)
    }

    fun size(): Int = synchronized(lock) { read().size }

    private fun read(): List<QueuedNotification> {
        if (!file.exists()) return emptyList()
        return file.readLines().mapNotNull(::parse)
    }

    private fun write(all: List<QueuedNotification>) {
        if (all.isEmpty()) {
            file.delete()
            return
        }
        file.writeText(all.joinToString(separator = "") { encode(it) + "\n" })
    }

    private fun encode(n: QueuedNotification): String = JSONObject()
        .put("k", n.key)
        .put("p", n.packageName)
        .put("t", n.title)
        .put("x", n.text)
        .put("a", n.postedAtMillis)
        .toString()

    // A corrupt line is skipped, never echoed.
    private fun parse(line: String): QueuedNotification? = try {
        val o = JSONObject(line)
        QueuedNotification(o.getString("k"), o.getString("p"), o.getString("t"), o.getString("x"), o.getLong("a"))
    } catch (e: JSONException) {
        null
    }

    companion object {
        const val CAP = 500
        const val FILE_NAME = "notification_queue.jsonl"
    }
}
