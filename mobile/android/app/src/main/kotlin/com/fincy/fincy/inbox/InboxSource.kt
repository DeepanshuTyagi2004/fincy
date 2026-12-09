package com.fincy.fincy.inbox

/**
 * The system SMS inbox, behind an interface so JVM tests use a fake. Columns
 * are read lazily and in order: [InboxRows.address] first, and
 * [InboxRows.body] only for senders the gate admitted.
 */
interface InboxSource {
    /**
     * Rows with `_id < beforeId` (when set) and `_id > afterId` (when set), in
     * `_id` order, at most [limit].
     */
    fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows

    /**
     * Rows with `date` between [fromMillis] and [toMillis] inclusive, nearest
     * [aroundMillis] first when the provider can sort, at most [limit].
     */
    fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows
}

/** A forward-only cursor over inbox rows. */
interface InboxRows {
    fun moveToNext(): Boolean

    fun id(): Long

    fun address(): String?

    /** Reads the message text. Call only after the sender passed the gate. */
    fun body(): String

    fun date(): Long

    fun close()
}
