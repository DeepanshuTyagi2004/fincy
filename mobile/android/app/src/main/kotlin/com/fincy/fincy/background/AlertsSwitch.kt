package com.fincy.fincy.background

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import androidx.core.app.NotificationManagerCompat
import androidx.work.WorkManager

interface ComponentToggler { fun setReceiverEnabled(on: Boolean) }

interface FlagStore {
    fun get(): Boolean
    fun put(on: Boolean)
}

interface ReadCanceller { fun cancelRead() }

/**
 * The payment-alerts switch for when the app is closed: the SMS receiver is only enabled
 * while it is on, and switching off stops any queued read.
 */
class AlertsSwitch(
    private val toggler: ComponentToggler,
    private val store: FlagStore,
    private val canceller: ReadCanceller,
) {
    val isOn: Boolean get() = store.get()

    fun set(on: Boolean) {
        store.put(on)
        toggler.setReceiverEnabled(on)
        if (!on) canceller.cancelRead()
    }

    companion object {
        private const val PREFS = "fincy_alerts"
        private const val KEY = "on"

        fun of(context: Context): AlertsSwitch {
            val app = context.applicationContext
            val prefs = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            return AlertsSwitch(
                toggler = object : ComponentToggler {
                    override fun setReceiverEnabled(on: Boolean) {
                        app.packageManager.setComponentEnabledSetting(
                            ComponentName(app, SmsReceiver::class.java),
                            if (on) PackageManager.COMPONENT_ENABLED_STATE_ENABLED else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                            PackageManager.DONT_KILL_APP,
                        )
                    }
                },
                store = object : FlagStore {
                    override fun get() = prefs.getBoolean(KEY, false)
                    override fun put(on: Boolean) { prefs.edit().putBoolean(KEY, on).apply() }
                },
                canceller = object : ReadCanceller {
                    override fun cancelRead() { WorkManager.getInstance(app).cancelUniqueWork(Schedules.UNIQUE_NAME) }
                },
            )
        }

        fun set(context: Context, on: Boolean) = of(context).set(on)

        fun isOn(context: Context): Boolean = of(context).isOn

        /** The gate for kicking a background read: [isOn] and notifications still allowed. */
        fun mayRead(context: Context): Boolean =
            mayReadInBackground(isOn(context), NotificationManagerCompat.from(context).areNotificationsEnabled())
    }
}
