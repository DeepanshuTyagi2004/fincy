package com.fincy.fincy.inbox

import com.fincy.fincy.gate.IngestGate

/**
 * An admitted message. A plain class, not a `data class`: a generated
 * `toString` would print the body.
 */
class AdmittedSms(
    val id: Long,
    val sender: String,
    val body: String,
    val receivedAtMillis: Long,
) {
    override fun toString(): String = "AdmittedSms(id=$id)"
}

/**
 * One message read to show the user. A plain class for the same reason as
 * [AdmittedSms].
 */
class OriginalSms(val sender: String, val body: String) {
    override fun toString(): String = "OriginalSms"
}

/**
 * One page. [scanned], [lowestId] and [highestId] cover every row looked at,
 * admitted or not, so the Dart cursor always moves.
 */
class InboxPage(
    val admitted: List<AdmittedSms>,
    val scanned: Int,
    val lowestId: Long?,
    val highestId: Long?,
) {
    override fun toString(): String = "InboxPage(admitted=${admitted.size}, scanned=$scanned)"
}

/**
 * Stateless paging over the inbox by `_id`. The body is read only for rows
 * whose sender passes [gate]; anything else is counted and skipped.
 */
class InboxReader(private val source: InboxSource, private val gate: IngestGate) {
    companion object {
        const val MAX_PAGE_SIZE = 500

        /** Dart stores the received time in whole seconds. */
        const val DATE_TOLERANCE_MILLIS = 1000L

        /** Clamps a caller-supplied page size to 1..[MAX_PAGE_SIZE]. */
        fun clampLimit(requested: Long): Int =
            requested.coerceIn(1L, MAX_PAGE_SIZE.toLong()).toInt()
    }

    /** Rows with `_id < beforeId` (all when null), newest first. */
    fun pageBefore(beforeId: Long?, limit: Int): InboxPage =
        page(beforeId, null, false, limit)

    /** Rows with `_id > afterId`, oldest first. */
    fun pageAfter(afterId: Long, limit: Int): InboxPage =
        page(null, afterId, true, limit)

    /**
     * The message with `_id` [id], only when its date is within
     * [DATE_TOLERANCE_MILLIS] of [receivedAtMillis]: Android reuses the id of
     * a deleted newest message, so the id alone may be another message. Not
     * gated: the user asked to see their own message, and it is never stored.
     */
    fun original(id: Long, receivedAtMillis: Long): OriginalSms? {
        val rows = source.query(id + 1, id - 1, true, 1)
        try {
            while (rows.moveToNext()) {
                if (rows.id() != id) continue
                if (kotlin.math.abs(rows.date() - receivedAtMillis) > DATE_TOLERANCE_MILLIS) return null
                return OriginalSms(rows.address() ?: "", rows.body())
            }
        } finally {
            rows.close()
        }
        return null
    }

    private fun page(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxPage {
        if (limit <= 0) return InboxPage(emptyList(), 0, null, null)
        val admitted = ArrayList<AdmittedSms>()
        var scanned = 0
        var lowest: Long? = null
        var highest: Long? = null
        val rows = source.query(beforeId, afterId, ascending, limit)
        try {
            while (scanned < limit && rows.moveToNext()) {
                scanned++
                val id = rows.id()
                lowest = if (lowest == null || id < lowest) id else lowest
                highest = if (highest == null || id > highest) id else highest
                val sender = rows.address()
                if (!gate.admitsSender(sender)) continue
                val body = rows.body()
                if (gate.admitsBody(body)) {
                    admitted += AdmittedSms(id, sender!!, body, rows.date())
                }
            }
        } finally {
            rows.close()
        }
        return InboxPage(admitted, scanned, lowest, highest)
    }
}
