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

/** The Android side of the hand-off, so the decision logic runs without a device. */
interface UpiLauncher {
    fun resolve(uri: String): UpiResolution

    /**
     * Starts an ACTION_VIEW of [uri], wrapped in the system chooser when
     * [chooser]. False when the system refuses to start it.
     */
    fun start(uri: String, chooser: Boolean): Boolean
}

/**
 * Hands a `upi://pay` URI to a UPI app. The URI string goes through unchanged.
 * The chooser is added only when the phone has no default handler: then the
 * resolver would show anyway, and the chooser is the one that lets the user
 * pick once or remember. Only the `upi` scheme (any case) is handed over.
 * Returns false when the URI is not UPI or no app can open it.
 */
class UpiHandoff(private val launcher: UpiLauncher) {
    fun open(uri: String): Boolean {
        if (!isUpiUri(uri)) return false
        val resolution = launcher.resolve(uri)
        if (resolution == UpiResolution.NONE) return false
        return launcher.start(uri, chooser = resolution == UpiResolution.SYSTEM_RESOLVER)
    }

    private fun isUpiUri(uri: String): Boolean {
        val colon = uri.indexOf(':')
        return colon > 0 && uri.substring(0, colon).equals("upi", ignoreCase = true)
    }
}
