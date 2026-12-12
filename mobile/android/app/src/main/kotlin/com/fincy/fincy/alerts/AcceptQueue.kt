package com.fincy.fincy.alerts

import android.content.Context

/** One string slot of app-private storage: the queue's whole state. */
interface KeyValue {
    fun get(): String?

    /** Stores [value]; null clears the slot. Durable before it returns. */
    fun put(value: String?)
}

/**
 * Yes taps waiting for the app to apply them: ledger id and category key, one per payment
 * (a later tap replaces an earlier one). Holds no message text, and nothing here logs.
 * Entries are lines `id:category`; a category key never holds a colon or a line break.
 */
class AcceptQueue(private val store: KeyValue) {
    /** Queues the answer; a blank category, or one that would break the line format, is ignored. */
    fun add(txnId: Long, category: String): Unit = synchronized(lock) {
        if (category.isBlank() || category.any { it == '\n' || it == '\r' }) return
        val kept = read().filterNot { it.first == txnId }
        write(kept + (txnId to category))
    }

    /** Returns the entries, oldest first, and leaves them queued until [ack]. */
    fun peek(): List<Pair<Long, String>> = synchronized(lock) { read() }

    /** Removes the entries equal to these (same id and category); a newer answer for an id stays. */
    fun ack(done: List<Pair<Long, String>>): Unit = synchronized(lock) {
        if (done.isEmpty()) return
        val gone = done.toSet()
        val all = read()
        val kept = all.filterNot { it in gone }
        if (kept.size == all.size) return
        if (kept.isEmpty()) store.put(null) else write(kept)
    }

    private fun read(): List<Pair<Long, String>> =
        store.get().orEmpty().lineSequence().mapNotNull(::parse).toList()

    private fun write(all: List<Pair<Long, String>>) =
        store.put(all.joinToString("\n") { "${it.first}:${it.second}" })

    // A corrupt line is skipped, never echoed.
    private fun parse(line: String): Pair<Long, String>? {
        val cut = line.indexOf(':')
        if (cut < 0) return null
        val id = line.substring(0, cut).toLongOrNull() ?: return null
        val category = line.substring(cut + 1)
        return if (category.isBlank()) null else id to category
    }

    companion object {
        // One lock for every instance: the receiver and each Pigeon call build their own.
        private val lock = Any()

        fun of(context: Context): AcceptQueue = AcceptQueue(PrefsKeyValue(context.applicationContext))
    }
}

/** [KeyValue] over a private SharedPreferences file (excluded from backup with the rest). */
class PrefsKeyValue(
    context: Context,
    file: String = "fincy_alert_accepts",
    private val key: String = "accepts",
) : KeyValue {
    private val prefs = context.getSharedPreferences(file, Context.MODE_PRIVATE)

    override fun get(): String? = prefs.getString(key, null)

    // commit, not apply: the receiver's process may end right after.
    override fun put(value: String?) {
        val edit = prefs.edit()
        if (value == null) edit.remove(key) else edit.putString(key, value)
        edit.commit()
    }
}
