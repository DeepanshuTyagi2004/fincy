package com.fincy.fincy.notify

import java.io.File
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.security.MessageDigest
import org.json.JSONArray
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
    /**
     * What the app acknowledges: this very item. Apps reuse [key], so it is a digest of all
     * five fields. Derived, never stored, so lines queued by an older version have one too.
     */
    val id: String
        get() = MessageDigest.getInstance("SHA-256")
            .digest(JSONArray(listOf(key, packageName, title, text, postedAtMillis)).toString().toByteArray())
            .joinToString("") { "%02x".format(it) }

    override fun toString(): String = "QueuedNotification(redacted)"
}

/**
 * Notifications waiting for the app to open: JSON lines in an app-private
 * file under `noBackupFilesDir`. Holds only the five fields of
 * [QueuedNotification], at most [CAP] (the oldest is dropped), and an entry is
 * removed only when the app [ack]s its id, so a failed ingest loses nothing. Nothing here logs.
 */
class NotificationQueue(dir: File) {
    private val file = File(dir, FILE_NAME)

    /** False when this very item is already queued (see [QueuedNotification.id]). */
    fun add(n: QueuedNotification): Boolean = synchronized(lock) {
        val all = read()
        if (all.any { it.id == n.id }) return false
        write((all + n).takeLast(CAP))
        true
    }

    /** Returns up to [limit] entries, oldest first, without removing them. */
    fun peek(limit: Int): List<QueuedNotification> = synchronized(lock) {
        if (limit <= 0) return emptyList()
        read().take(limit)
    }

    /** Removes the entries with these ids; unknown ids are ignored. */
    fun ack(ids: List<String>) = synchronized(lock) {
        if (ids.isEmpty()) return
        val gone = ids.toSet()
        write(read().filterNot { it.id in gone })
    }

    /** Removes every entry. */
    fun clear() = synchronized(lock) { write(emptyList()) }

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
        // Temp file then rename, so a crash mid-write never leaves half a queue.
        val tmp = File(file.parentFile, "$FILE_NAME.tmp")
        tmp.writeText(all.joinToString(separator = "") { encode(it) + "\n" })
        Files.move(tmp.toPath(), file.toPath(), StandardCopyOption.ATOMIC_MOVE)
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
        // One lock for every instance: the listener and each Pigeon call build
        // their own queue over the same file.
        private val lock = Any()
        const val CAP = 500
        const val FILE_NAME = "notification_queue.jsonl"
    }
}
