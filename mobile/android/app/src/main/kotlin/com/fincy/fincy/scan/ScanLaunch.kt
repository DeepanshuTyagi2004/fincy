package com.fincy.fincy.scan

import com.fincy.fincy.contract.LaunchRoutePort

/**
 * What marks an Android launch as "open the scanner": the Quick Settings tile
 * or the home-screen widget (an extra), or the static shortcut (`fincy://scan`).
 */
object ScanLaunch {
    const val ROUTE = "/scan"
    const val EXTRA = "com.fincy.fincy.SCAN_LAUNCH"
    const val SCAN_URI = "fincy://scan"

    /** A recreation or restore (saved state present) must not reopen the scanner. */
    fun captureOnCreate(savedInstanceState: Any?): Boolean = savedInstanceState == null

    fun routeFor(dataString: String?, extraFlag: Boolean): String? =
        if (dataString == SCAN_URI || extraFlag) ROUTE else null
}

/** Holds the route until Dart reads it, once. */
class LaunchRouteStore : LaunchRoutePort {
    private var route: String? = null

    /**
     * Latest launch wins; a non-scan intent leaves a pending route alone. [routeExtra] is a
     * route an own notification or the payment popup asks for: only a payment detail path, the
     * paywall or Balance checks is accepted, since an exported activity can receive any extra.
     */
    fun capture(dataString: String?, extraFlag: Boolean, routeExtra: String? = null) {
        val fromExtra = routeExtra?.takeIf { accepts(it) }
        (fromExtra ?: ScanLaunch.routeFor(dataString, extraFlag))?.let { route = it }
    }

    override fun consume(): String? = route.also { route = null }

    companion object {
        const val ROUTE_EXTRA = "com.fincy.fincy.LAUNCH_ROUTE"
        const val PAYWALL_ROUTE = "/paywall"
        const val BALANCE_CHECKS_ROUTE = "/balance-checks"
        private val TXN_ROUTE = Regex("^/txn/\\d{1,18}$")

        /** The routes a notification or the popup may open the app at. */
        fun accepts(route: String): Boolean = route == PAYWALL_ROUTE || route == BALANCE_CHECKS_ROUTE || TXN_ROUTE.matches(route)
    }
}
