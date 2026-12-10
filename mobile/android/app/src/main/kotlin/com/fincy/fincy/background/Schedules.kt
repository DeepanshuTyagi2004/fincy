package com.fincy.fincy.background

import android.content.Context
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.OutOfQuotaPolicy
import androidx.work.WorkManager
import java.util.concurrent.atomic.AtomicBoolean

/** Set by every kick: a read is owed. The worker takes it before each round. */
object ReadAgain {
    private val flag = AtomicBoolean(false)

    fun set() = flag.set(true)

    /** Reads and clears. */
    fun consume(): Boolean = flag.getAndSet(false)
}

/** What [Schedules] needs from the work queue. */
interface ReadQueue {
    /** Chains a read after any running one (APPEND_OR_REPLACE). */
    fun enqueue()
}

object Schedules {
    const val UNIQUE_NAME = "fincy-read"

    /** The periodic fallback read for Gmail. It only kicks [UNIQUE_NAME], so reads never overlap. */
    const val PERIODIC_NAME = "fincy-read-periodic"
    const val PERIODIC_TAG = "fincy-read-periodic"
    const val PERIODIC_MINUTES = 15L

    fun kickRead(context: Context) = kick(workQueue(context.applicationContext))

    /**
     * Always flags first, so a worker finishing right now still sees it, then chains a run.
     * A chained run whose flag a running worker already took exits at once.
     */
    fun kick(queue: ReadQueue) {
        ReadAgain.set()
        queue.enqueue()
    }

    private fun workQueue(app: Context) = object : ReadQueue {
        override fun enqueue() {
            val request = OneTimeWorkRequestBuilder<ReadWorker>()
                .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                .build()
            WorkManager.getInstance(app).enqueueUniqueWork(UNIQUE_NAME, ExistingWorkPolicy.APPEND_OR_REPLACE, request)
        }
    }
}
