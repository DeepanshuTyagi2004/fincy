package com.fincy.fincy.notify

/**
 * Apps whose notification only wakes the background read. Separate from [NotificationAllowlist]
 * on purpose: a notification from one of these is never parsed or queued, and its title, text
 * and extras are never read. Only the fact that it was posted is used.
 */
object GmailWake {
    val packages: Set<String> = setOf("com.google.android.gm")

    fun contains(packageName: String?): Boolean = packageName != null && packageName in packages
}
