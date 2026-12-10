package com.fincy.fincy.background

import android.content.Context
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import com.fincy.fincy.notify.GmailWake
import java.util.concurrent.TimeUnit

/** The periodic read job: [ensure] queues it once (an existing one is kept), [cancel] removes it. */
interface PeriodicRead {
    fun ensure()
    fun cancel()
}

/**
 * Whether Gmail may drive the background read: the app sends "payment alerts on, notifications
 * granted and Gmail linked" through [set]. The effective state also needs the alerts switch
 * ([alerts]) on. While effective, a Gmail notification wakes a read ([shouldWake]) and a periodic
 * job reads every 15 minutes; otherwise the job is cancelled. Holds no mail data: only booleans.
 */
class GmailBackground(
    private val alerts: FlagStore,
    private val flag: FlagStore,
    private val periodic: PeriodicRead,
) {
    val isOn: Boolean get() = flag.get()

    /** Alerts on AND Gmail on. */
    val effective: Boolean get() = alerts.get() && flag.get()

    fun set(on: Boolean) {
        flag.put(on)
        sync()
    }

    /** Brings the periodic job in line with [effective]; also called when the alerts switch changes. */
    fun sync() = if (effective) periodic.ensure() else periodic.cancel()

    companion object {
        private const val PREFS = "fincy_alerts"
        private const val KEY = "gmail_background"

        internal fun flagStore(app: Context): FlagStore {
            val prefs = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            return object : FlagStore {
                override fun get() = prefs.getBoolean(KEY, false)
                override fun put(on: Boolean) { prefs.edit().putBoolean(KEY, on).apply() }
            }
        }

        fun of(context: Context): GmailBackground {
            val app = context.applicationContext
            return GmailBackground(AlertsSwitch.flagStore(app), flagStore(app), WorkPeriodicRead(app))
        }

        /**
         * The listener's gate for a posted notification: the app is Gmail, the alerts gate
         * ([mayRead]) is open and the Gmail flag is on. Pure, for the JVM.
         */
        fun shouldWake(packageName: String?, mayRead: Boolean, gmailOn: Boolean): Boolean =
            GmailWake.contains(packageName) && mayRead && gmailOn
    }
}

internal class WorkPeriodicRead(private val app: Context) : PeriodicRead {
    override fun ensure() {
        val request = PeriodicWorkRequestBuilder<ReadWorker>(Schedules.PERIODIC_MINUTES, TimeUnit.MINUTES)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .addTag(Schedules.PERIODIC_TAG)
            .build()
        // KEEP leaves an existing job as it is: if the constraints or period ever change, switch
        // to ExistingPeriodicWorkPolicy.UPDATE.
        WorkManager.getInstance(app)
            .enqueueUniquePeriodicWork(Schedules.PERIODIC_NAME, ExistingPeriodicWorkPolicy.KEEP, request)
    }

    override fun cancel() {
        WorkManager.getInstance(app).cancelUniqueWork(Schedules.PERIODIC_NAME)
    }
}
