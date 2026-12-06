package com.fincy.fincy.permission

enum class PermissionState { GRANTED, DENIED, PERMANENTLY_DENIED }

/** Pure rule for the SMS permission state, so the JVM can test it. */
object SmsPermissionResolver {
    /**
     * [askedBefore] is persisted by us (Android cannot tell "never asked" from
     * "asked, don't ask again"): denied with no rationale after a prior request
     * means the system will not show the prompt again.
     */
    fun resolve(granted: Boolean, askedBefore: Boolean, showRationale: Boolean): PermissionState = when {
        granted -> PermissionState.GRANTED
        askedBefore && !showRationale -> PermissionState.PERMANENTLY_DENIED
        else -> PermissionState.DENIED
    }
}
