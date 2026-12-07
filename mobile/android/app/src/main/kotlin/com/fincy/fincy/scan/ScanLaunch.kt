package com.fincy.fincy.scan

import com.fincy.fincy.contract.LaunchRoutePort

/**
 * What marks an Android launch as "open the scanner": the "Fincy Scan" alias,
 * the Quick Settings tile (an extra) or the static shortcut (`fincy://scan`).
 */
object ScanLaunch {
    const val ROUTE = "/scan"
    const val EXTRA = "com.fincy.fincy.SCAN_LAUNCH"
    const val ALIAS_CLASS = "com.fincy.fincy.ScanAlias"
    const val SCAN_URI = "fincy://scan"

    /** A recreation or restore (saved state present) must not reopen the scanner. */
    fun captureOnCreate(savedInstanceState: Any?): Boolean = savedInstanceState == null

    fun routeFor(componentClass: String?, dataString: String?, extraFlag: Boolean): String? =
        if (componentClass == ALIAS_CLASS || dataString == SCAN_URI || extraFlag) ROUTE else null
}

/** Holds the route until Dart reads it, once. */
class LaunchRouteStore : LaunchRoutePort {
    private var route: String? = null

    /** Latest launch wins; a non-scan intent leaves a pending route alone. */
    fun capture(componentClass: String?, dataString: String?, extraFlag: Boolean) {
        ScanLaunch.routeFor(componentClass, dataString, extraFlag)?.let { route = it }
    }

    override fun consume(): String? = route.also { route = null }
}
