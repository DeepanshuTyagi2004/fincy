package com.fincy.fincy.scan

/** What the phone has for a `upi://` URI. */
enum class UpiResolution { NONE, SYSTEM_RESOLVER, APP }

/** The Android side of the hand-off, so the decision logic runs without a device. */
interface UpiLauncher {
    fun resolve(uri: String): UpiResolution

    /** Starts an ACTION_VIEW of [uri], wrapped in the system chooser when [chooser]. */
    fun start(uri: String, chooser: Boolean)
}

/**
 * Hands a `upi://pay` URI to a UPI app. The URI string goes through unchanged.
 * The chooser is added only when the phone has no default handler: then the
 * resolver would show anyway, and the chooser is the one that lets the user
 * pick once or remember. Returns false when no app can open the URI.
 */
class UpiHandoff(private val launcher: UpiLauncher) {
    fun open(uri: String): Boolean {
        val resolution = launcher.resolve(uri)
        if (resolution == UpiResolution.NONE) return false
        launcher.start(uri, chooser = resolution == UpiResolution.SYSTEM_RESOLVER)
        return true
    }
}
