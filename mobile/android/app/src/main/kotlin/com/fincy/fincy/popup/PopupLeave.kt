package com.fincy.fincy.popup

/**
 * Whether a popup that stops being visible must close. It must, once the user leaves it (Home,
 * screen off, another app): it is not in Recents and would linger unlocked with its engine.
 * It must not while a screen it asked a result from (the contact or photo picker, the device
 * unlock) is on top, or the half-entered split is lost. That is why the manifest has no
 * `noHistory`, which cannot tell the two apart.
 */
class PopupLeave {
    private var awaitingResult = false

    /** Every start goes through here; a negative code asks for no result. */
    fun started(requestCode: Int) {
        if (requestCode >= 0) awaitingResult = true
    }

    fun returned() {
        awaitingResult = false
    }

    fun closeOnStop(changingConfigurations: Boolean): Boolean = !awaitingResult && !changingConfigurations
}
