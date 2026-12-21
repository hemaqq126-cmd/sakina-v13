package com.sakina.sakina

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent

/**
 * The small home-screen widget (2x2).
 *
 * v1.4.8: it draws the same verse card as the large one — «قَدْ أَفْلَحَ مَن
 * تَزَكَّىٰ» with its reference, gold on the deep emerald. He asked for the card
 * he sees inside the app; the next-prayer strip it used to show is gone from
 * the launcher.
 */
class SakinaWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(
                id,
                AyahWidgetProvider.verseCard(context, R.layout.sakina_widget, withClose = false)
            )
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> AyahWidgetProvider.refresh(context)
        }
    }

    companion object {
        /**
         * Kept so the Flutter side keeps compiling; the card no longer shows a
         * prayer line. The next prayer lives on the home screen of the app.
         */
        fun save(context: Context, prayer: String, time: String, count: String) {
            context.getSharedPreferences("sakina_widget", Context.MODE_PRIVATE).edit()
                .putString("prayer", prayer)
                .putString("time", time)
                .putString("count", count)
                .apply()
        }

        fun refresh(context: Context) = AyahWidgetProvider.refresh(context)
    }
}
