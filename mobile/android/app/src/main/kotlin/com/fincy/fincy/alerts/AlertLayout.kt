package com.fincy.fincy.alerts

import com.fincy.fincy.contract.AlertBatchMsg

/** One button on a notification: [action] is `split` or `change`. */
class ActionSpec(val label: String, val action: String)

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
)

class AlertLayout(val children: List<AlertSpec>, val summary: AlertSpec) {
    companion object {
        const val SUMMARY_ID = -1
        const val ACTION_SPLIT = "split"
        const val ACTION_CHANGE = "change"

        /**
         * Whether the batch is worth posting: one already past its clear time would never
         * time out. The children share the summary's timeout, so this covers both.
         */
        fun shouldPost(layout: AlertLayout): Boolean = layout.summary.timeoutAfterMs > 0

        /** Pure: maps the batch onto notification specs; the poster only draws them. */
        fun layout(batch: AlertBatchMsg, nowMillis: Long): AlertLayout {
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
                    actions = listOf(
                        ActionSpec(it.splitLabel, ACTION_SPLIT),
                        ActionSpec(it.changeLabel, ACTION_CHANGE),
                    ),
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
