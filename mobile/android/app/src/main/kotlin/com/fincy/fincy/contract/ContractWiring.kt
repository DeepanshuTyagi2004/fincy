package com.fincy.fincy.contract

import android.content.Context
import com.fincy.fincy.alerts.AndroidAlertPort
import com.fincy.fincy.background.AlertsSwitch
import com.fincy.fincy.background.AndroidLeasePort
import com.fincy.fincy.background.GmailBackground
import com.fincy.fincy.gate.IngestGate
import com.fincy.fincy.inbox.ContentResolverInboxSource
import com.fincy.fincy.inbox.InboxReader
import com.fincy.fincy.notify.AndroidNotificationPort
import com.fincy.fincy.permission.HeadlessSmsPermissions
import com.fincy.fincy.permission.SmsPermissionPort
import com.fincy.fincy.scan.AndroidUpiLauncher
import com.fincy.fincy.scan.UpiHandoff
import io.flutter.embedding.engine.FlutterEngine
import android.os.Handler
import android.os.Looper
import java.util.concurrent.Executor
import java.util.concurrent.Executors

/** Hooks the host contract onto an engine: the one place a [ContractHost] is built. */
object ContractWiring {
    /** Where a contended ingest-lease acquire waits, off the main thread. */
    private val leaseWaiters = Executors.newCachedThreadPool()
    private val mainExecutor = Executor(Handler(Looper.getMainLooper())::post)

    /**
     * [permissions] and [launchRoute] come from the activity when there is one; a headless
     * engine gets a read-only permission view and no launch route.
     */
    fun attach(
        context: Context,
        engine: FlutterEngine,
        permissions: SmsPermissionPort = HeadlessSmsPermissions(context),
        launchRoute: LaunchRoutePort = LaunchRoutePort { null },
        leaseOwner: Any = Any(),
        onClosePopup: () -> Unit = {},
        onOpenApp: (String) -> Unit = {},
        onHideInRecents: (Boolean) -> Unit = {},
    ) {
        val gate = IngestGate()
        val reader = InboxReader(ContentResolverInboxSource(context.contentResolver), gate)
        FincyHostApi.setUp(
            engine.dartExecutor.binaryMessenger,
            ContractHost(
                gate,
                reader,
                permissions,
                UpiHandoff(AndroidUpiLauncher(context)),
                launchRoute,
                AndroidNotificationPort(context),
                AndroidAlertPort(
                    context,
                    onEnabled = { AlertsSwitch.set(context, it) },
                    onGmailBackground = { GmailBackground.of(context).set(it) },
                    onClosePopup = onClosePopup,
                    onOpenApp = onOpenApp,
                ),
                AndroidLeasePort(leaseOwner),
                background = leaseWaiters,
                mainThread = mainExecutor,
                recents = onHideInRecents,
            ),
        )
    }
}
