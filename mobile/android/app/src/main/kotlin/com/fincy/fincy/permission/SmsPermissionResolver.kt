package com.fincy.fincy.permission

enum class PermissionState { GRANTED, DENIED, PERMANENTLY_DENIED }

/** Pure rule for the SMS permission state, so the JVM can test it. */
object SmsPermissionResolver {
    /** From this many asks on, "denied, no rationale" means the system will not show the prompt again. */
    private const val SETTLED = 2

    /**
     * [asks] is persisted by us (see [asksAfter]): Android cannot tell "never asked" from "asked,
     * don't ask again", nor either from a prompt the user closed without an answer.
     */
    fun resolve(granted: Boolean, asks: Int, showRationale: Boolean): PermissionState = when {
        granted -> PermissionState.GRANTED
        asks >= SETTLED && !showRationale -> PermissionState.PERMANENTLY_DENIED
        else -> PermissionState.DENIED
    }

    /**
     * The count to keep after an ask. An answer (allowed, or refused with a rationale to show)
     * settles it. No answer counts one: the first time the prompt was most likely closed, a second
     * time the system is probably not showing it.
     */
    fun asksAfter(asks: Int, granted: Boolean, showRationale: Boolean): Int =
        if (granted || showRationale) SETTLED else minOf(asks + 1, SETTLED)
}
