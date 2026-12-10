package com.fincy.fincy.background

import android.content.Context
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.OutOfQuotaPolicy
import androidx.work.WorkInfo
import androidx.work.WorkManager
import java.util.concurrent.atomic.AtomicBoolean

/** Set when a kick lands while a read is already queued or running: it must read once more. */
object ReadAgain {
    private val flag = AtomicBoolean(false)

    fun set() = flag.set(true)

    /** Reads and clears. */
    fun consume(): Boolean = flag.getAndSet(false)
}

/** What [Schedules] needs from the work queue. */
interface ReadQueue {
    /** A read is enqueued or running. */
    fun isActive(): Boolean

    /** Enqueues a read; a no-op while one is already enqueued (KEEP). */
    fun enqueue()
}

object Schedules {
    const val UNIQUE_NAME = "fincy-read"

    fun kickRead(context: Context) = kick(workQueue(context.applicationContext))

    fun kick(queue: ReadQueue) {
        // Order matters: flag first, so a worker finishing right now still sees it.
        if (queue.isActive()) ReadAgain.set()
        queue.enqueue()
    }

    private fun workQueue(app: Context) = object : ReadQueue {
        private val wm get() = WorkManager.getInstance(app)

        override fun isActive(): Boolean =
            wm.getWorkInfosForUniqueWork(UNIQUE_NAME).get().any {
                it.state == WorkInfo.State.ENQUEUED || it.state == WorkInfo.State.RUNNING || it.state == WorkInfo.State.BLOCKED
            }

        override fun enqueue() {
            val request = OneTimeWorkRequestBuilder<ReadWorker>()
                .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                .build()
            wm.enqueueUniqueWork(UNIQUE_NAME, ExistingWorkPolicy.KEEP, request)
        }
    }
}
