package com.fincy.fincy.notify

import android.content.Context
import android.content.Intent
import android.provider.Settings

/** What the contract host needs from the notification listener side. */
interface NotificationPort {
    /** Whether the user has switched Fincy on under Notification access. */
    fun accessEnabled(): Boolean

    fun openAccessSettings()

    /** Up to [limit] queued notifications, oldest first, left in the queue. */
    fun peek(limit: Int): List<QueuedNotification>

    /** Removes the queued notifications with these keys. */
    fun ack(keys: List<String>)

    /** Empties the queue. */
    fun clear()

    /** Keeps the gate patterns for the listener to use while the app is closed. */
    fun savePolicy(senderPattern: String, currencyPattern: String, credentialPatterns: List<String>)

    /** No listener wired: access off, nothing queued. */
    object None : NotificationPort {
        override fun accessEnabled() = false
        override fun openAccessSettings() {}
        override fun peek(limit: Int) = emptyList<QueuedNotification>()
        override fun ack(keys: List<String>) {}
        override fun clear() {}
        override fun savePolicy(senderPattern: String, currencyPattern: String, credentialPatterns: List<String>) {}
    }
}

/** The real thing: Android's listener settings plus the app-private queue. */
class AndroidNotificationPort(private val context: Context) : NotificationPort {
    private val dir get() = context.noBackupFilesDir

    override fun accessEnabled(): Boolean =
        Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
            .orEmpty()
            .split(':')
            .any { it.startsWith(context.packageName + "/") }

    override fun openAccessSettings() {
        context.startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    override fun peek(limit: Int): List<QueuedNotification> = NotificationQueue(dir).peek(limit)

    override fun ack(keys: List<String>) = NotificationQueue(dir).ack(keys)

    override fun clear() = NotificationQueue(dir).clear()

    override fun savePolicy(senderPattern: String, currencyPattern: String, credentialPatterns: List<String>) =
        GatePolicyStore(dir).save(senderPattern, currencyPattern, credentialPatterns)
}
