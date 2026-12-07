package com.fincy.fincy.scan

/** What the Quick Settings tile starts, without Android types so it can be tested. */
data class TileLaunch(
    val componentClass: String,
    val extra: String,
    /** API 34+: startActivityAndCollapse takes a PendingIntent; below, an Intent. */
    val usePendingIntent: Boolean,
) {
    companion object {
        const val MAIN_ACTIVITY = "com.fincy.fincy.MainActivity"
        const val PENDING_INTENT_API = 34

        fun forSdk(sdkInt: Int) = TileLaunch(MAIN_ACTIVITY, ScanLaunch.EXTRA, sdkInt >= PENDING_INTENT_API)
    }
}
