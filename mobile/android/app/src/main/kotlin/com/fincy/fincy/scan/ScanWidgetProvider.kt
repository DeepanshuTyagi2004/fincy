package com.fincy.fincy.scan

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import com.fincy.fincy.R

/** The "Scan to pay" home-screen widget: one tap opens the scanner. */
class ScanWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        val launch = ScanWidgetLaunch.create()
        val intent = Intent()
            .setComponent(ComponentName(context.packageName, launch.componentClass))
            .addFlags(launch.intentFlags)
            .putExtra(launch.extra, true)
        val pending = PendingIntent.getActivity(context, 0, intent, launch.pendingFlags)
        val views = RemoteViews(context.packageName, R.layout.scan_widget)
        views.setOnClickPendingIntent(R.id.scan_widget_root, pending)
        manager.updateAppWidget(appWidgetIds, views)
    }
}
