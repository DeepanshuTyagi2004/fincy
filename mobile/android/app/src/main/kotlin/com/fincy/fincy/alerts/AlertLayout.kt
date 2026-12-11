package com.fincy.fincy.alerts

import com.fincy.fincy.contract.AlertBatchMsg
import com.fincy.fincy.contract.PaymentAlertMsg

/** One button on a notification: [action] is `accept`, `split` or `change`; [category] is the accept's answer. */
class ActionSpec(val label: String, val action: String, val category: String? = null)

/**
 * One notification, as plain values. Holds message text: a plain class, never a
 * `data class`, so nothing can print it by accident.
 */
class AlertSpec(
    val id: Int,
    /** The ledger id a child stands for; 0 for the summary. */
    val txnId: Long,
    val title: String,
    val body: String,
    val group: String,
    val isGroupSummary: Boolean,
    /** The summary's inbox lines; empty for a child. */
    val lines: List<String>,
    val publicTitle: String,
    val timeoutAfterMs: Long,
    val actions: List<ActionSpec>,
    val ongoing: Boolean = true,
    val autoCancel: Boolean = false,
    val onlyAlertOnce: Boolean = true,
    val visibilityPrivate: Boolean = true,
    /** UTC epoch millis the header time shows; 0 for the summary (the system time). */
    val whenMillis: Long = 0L,
    val subText: String = "",
    /** The large icon: a circle in [badgeArgb] with [badgeLetter]; none for the summary. */
    val badgeLetter: String = "",
    val badgeArgb: Int = 0,
    /** Android 14+: the category a swipe-away answers; null when there is no suggestion. */
    val dismissAccept: String? = null,
    /** UTC epoch millis the alert is cleared at; the swipe's receiver checks it. */
    val clearAtMillis: Long = 0L,
    /** The amount in paise and the payee text for the popup's header before the ledger opens; 0 and empty for the summary. */
    val amountPaise: Long = 0L,
    val payee: String = "",
    /** Android 14+: the swipe hint line shown under the body when expanded; empty for none and for the summary. */
    val hint: String = "",
)

class AlertLayout(val children: List<AlertSpec>, val summary: AlertSpec) {
    companion object {
        const val SUMMARY_ID = -1
        const val ACTION_ACCEPT = "accept"
        const val ACTION_SPLIT = "split"
        const val ACTION_CHANGE = "change"

        /**
         * Whether the batch is worth posting: one already past its clear time would never
         * time out. The children share the summary's timeout, so this covers both.
         */
        fun shouldPost(layout: AlertLayout): Boolean = layout.summary.timeoutAfterMs > 0

        /**
         * The summary stands for children: post it only when a child is being posted now or
         * one is still on screen, so a swiped-away group never comes back as a bare summary.
         */
        fun shouldPostSummary(postingChildren: Int, activeChildren: Int): Boolean =
            postingChildren > 0 || activeChildren > 0

        /** Yes first (when there is a suggestion and no swipe answers it), then Split and Change. */
        private fun actionsOf(alert: PaymentAlertMsg, swipeAccepts: Boolean): List<ActionSpec> {
            val label = alert.acceptLabel
            val category = alert.acceptCategory
            val yes = if (!swipeAccepts && label != null && category != null) listOf(ActionSpec(label, ACTION_ACCEPT, category)) else emptyList()
            return yes + listOf(ActionSpec(alert.splitLabel, ACTION_SPLIT), ActionSpec(alert.changeLabel, ACTION_CHANGE))
        }

        /**
         * Pure: maps the batch onto notification specs; the poster only draws them.
         * [swipeAccepts] (Android 14+): a swipe answers the suggestion, so there is no Yes button.
         */
        fun layout(batch: AlertBatchMsg, nowMillis: Long, swipeAccepts: Boolean): AlertLayout {
            val timeout = (batch.clearAtMillis - nowMillis).coerceAtLeast(0L)
            val children = batch.alerts.map {
                AlertSpec(
                    id = it.txnId.toInt(),
                    txnId = it.txnId,
                    title = it.title,
                    body = it.body,
                    group = batch.groupKey,
                    isGroupSummary = false,
                    lines = emptyList(),
                    publicTitle = batch.publicText,
                    timeoutAfterMs = timeout,
                    actions = actionsOf(it, swipeAccepts),
                    whenMillis = it.occurredAtMillis,
                    subText = it.subText,
                    badgeLetter = it.badgeLetter,
                    badgeArgb = it.badgeArgb.toInt(),
                    dismissAccept = if (swipeAccepts) it.acceptCategory else null,
                    clearAtMillis = batch.clearAtMillis,
                    amountPaise = it.amountPaise,
                    payee = it.payee,
                    hint = when {
                        !swipeAccepts -> ""
                        it.acceptCategory != null -> batch.swipeAcceptHint
                        else -> batch.swipeDismissHint
                    },
                )
            }
            val summary = AlertSpec(
                id = SUMMARY_ID,
                txnId = 0L,
                title = batch.summaryTitle,
                body = batch.summaryLines.firstOrNull().orEmpty(),
                group = batch.groupKey,
                isGroupSummary = true,
                lines = batch.summaryLines,
                publicTitle = batch.publicText,
                timeoutAfterMs = timeout,
                actions = emptyList(),
            )
            return AlertLayout(children, summary)
        }
    }
}
