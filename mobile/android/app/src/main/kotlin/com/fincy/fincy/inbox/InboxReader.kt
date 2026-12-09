package com.fincy.fincy.inbox

import com.fincy.fincy.contract.InboxTopMsg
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

        /** Rows looked at by [find]; a two-minute window holds few messages. */
        const val FIND_LIMIT = 200

        /** Upper bound for the [find] window: ten minutes. */
        const val MAX_WINDOW_MILLIS = 600_000L

        private val PREFIX = Regex("^[A-Z]{2}-")
        private val SUFFIX = Regex("-[A-Z]$")
        private val NUMBER = Regex("\\d[\\d,]*(?:\\.\\d+)?")

        /** Upper case, without an operator prefix ("VM-") or a category suffix ("-S"). */
        fun senderCode(address: String): String =
            address.trim().uppercase().replace(PREFIX, "").replace(SUFFIX, "")

        /** True when both addresses name the same sender code. */
        fun sameSender(wanted: String, actual: String?): Boolean =
            actual != null && senderCode(wanted) == senderCode(actual)

        /** The number in [text] ("Rs.1,000.00", "INR 1000", "₹1,000"), or null. */
        fun parseAmount(text: String?): java.math.BigDecimal? {
            val match = NUMBER.find(text ?: return null) ?: return null
            return match.value.replace(",", "").toBigDecimalOrNull()
        }

        /** True when [body] holds [amount] as a whole number token, in any grouping. */
        fun bodyHasAmount(body: String, amount: java.math.BigDecimal): Boolean =
            NUMBER.findAll(body).any {
                it.value.trimEnd('.').replace(",", "").toBigDecimalOrNull()?.compareTo(amount) == 0
            }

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

    /** The newest row's id and date, no text; null when the inbox is empty. */
    fun top(): InboxTopMsg? = source.top()?.let { InboxTopMsg(it.id, it.dateMillis) }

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

    /**
     * Fallback when the stored id is missing or stale: the message received
     * within [windowMs] of [receivedAtMillis] whose sender matches [address]
     * (see [sameSender]) and, when [amountText] parses, whose body mentions
     * that amount (see [bodyHasAmount]). The nearest in time wins. A blank
     * [address] or unparsable [amountText] drops that filter. Like [original],
     * not gated and never stored.
     */
    fun find(address: String?, receivedAtMillis: Long, windowMs: Long, amountText: String?): OriginalSms? {
        val window = windowMs.coerceIn(0L, MAX_WINDOW_MILLIS)
        val wanted = parseAmount(amountText)
        val rows = source.queryWindow(receivedAtMillis - window, receivedAtMillis + window, receivedAtMillis, FIND_LIMIT)
        var best: OriginalSms? = null
        var bestGap = Long.MAX_VALUE
        var scanned = 0
        try {
            while (scanned < FIND_LIMIT && rows.moveToNext()) {
                scanned++
                val gap = kotlin.math.abs(rows.date() - receivedAtMillis)
                if (gap > window || gap >= bestGap) continue
                val sender = rows.address()
                if (!address.isNullOrBlank() && !sameSender(address, sender)) continue
                val body = rows.body()
                if (wanted != null && !bodyHasAmount(body, wanted)) continue
                best = OriginalSms(sender ?: "", body)
                bestGap = gap
            }
        } finally {
            rows.close()
        }
        return best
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
