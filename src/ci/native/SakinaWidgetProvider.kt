package com.sakina.sakina

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Home-screen widget: the next prayer and today's count. It reads a small
 * snapshot the Flutter side writes, so it never computes anything itself.
 */
class SakinaWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context))
        }
    }

    companion object {
        private const val PREFS = "sakina_widget"

        fun save(context: Context, prayer: String, time: String, count: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("prayer", prayer)
                .putString("time", time)
                .putString("count", count)
                .apply()
        }

        fun refresh(context: Context) {
            try {
                val manager = AppWidgetManager.getInstance(context) ?: return
                val ids = manager.getAppWidgetIds(
                    ComponentName(context, SakinaWidgetProvider::class.java)
                )
                for (id in ids) {
                    manager.updateAppWidget(id, buildViews(context))
                }
            } catch (_: Exception) {
            }
        }

        private fun buildViews(context: Context): RemoteViews {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.sakina_widget)
            views.setTextViewText(R.id.w_prayer, p.getString("prayer", "—"))
            views.setTextViewText(R.id.w_time, p.getString("time", ""))
            views.setTextViewText(R.id.w_count, p.getString("count", "0"))
            try {
                val open = Intent(context, MainActivity::class.java)
                val flags = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.M)
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                else PendingIntent.FLAG_UPDATE_CURRENT
                views.setOnClickPendingIntent(
                    R.id.w_root,
                    PendingIntent.getActivity(context, 0, open, flags)
                )
            } catch (_: Exception) {
            }
            return views
        }
    }
}
