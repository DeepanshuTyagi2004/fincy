package com.fincy.fincy.scan

/** What the phone has for a `upi://` URI. */
enum class UpiResolution {
    NONE,
    SYSTEM_RESOLVER,
    APP;

    companion object {
        /**
         * [apps] is how many activities can open the URI; [defaultPackage] is
         * what resolveActivity answered (null, the system resolver "android",
         * or the user's default app).
         */
        fun of(apps: Int, defaultPackage: String?): UpiResolution = when {
            apps == 0 -> NONE
            defaultPackage != null && defaultPackage != "android" -> APP
            apps == 1 -> APP
            else -> SYSTEM_RESOLVER
        }
    }
}

/** A UPI app on the phone: [icon] is a PNG of about 96 px. */
class UpiAppInfo(val packageName: String, val label: String, val icon: ByteArray)

/** The Android side of the hand-off, so the decision logic runs without a device. */
interface UpiLauncher {
    fun resolve(uri: String): UpiResolution

    /**
     * Starts an ACTION_VIEW of [uri], wrapped in the system chooser when
     * [chooser]. False when the system refuses to start it.
     */
    fun start(uri: String, chooser: Boolean): Boolean

    /**
     * Starts an ACTION_VIEW of [uri] restricted to [packageName]. False when
     * that package is not installed, no longer handles the URI, or refuses.
     */
    fun startIn(uri: String, packageName: String): Boolean

    /** Every activity that handles `upi://pay`, one entry per activity. */
    fun apps(): List<UpiAppInfo>
}

/**
 * Hands a `upi://pay` URI to a UPI app. The URI string goes through unchanged.
 * The chooser is added only when the phone has no default handler: then the
 * resolver would show anyway, and the chooser is the one that lets the user
 * pick once or remember. Only the `upi` scheme (any case) is handed over.
 * With a [packageName] the URI goes to that app only; a package that is gone
 * or refuses is a false, so Dart can ask the user again.
 * Returns false when the URI is not UPI or no app can open it.
 */
class UpiHandoff(private val launcher: UpiLauncher) {
    /** The UPI apps, one per package, sorted by label. */
    fun apps(): List<UpiAppInfo> =
        launcher.apps()
            .distinctBy { it.packageName }
            .sortedBy { it.label.lowercase() }

    fun open(uri: String, packageName: String? = null): Boolean {
        if (!isUpiUri(uri)) return false
        if (!packageName.isNullOrBlank()) return launcher.startIn(uri, packageName)
        val resolution = launcher.resolve(uri)
        if (resolution == UpiResolution.NONE) return false
        return launcher.start(uri, chooser = resolution == UpiResolution.SYSTEM_RESOLVER)
    }

    private fun isUpiUri(uri: String): Boolean {
        val colon = uri.indexOf(':')
        return colon > 0 && uri.substring(0, colon).equals("upi", ignoreCase = true)
    }
}
