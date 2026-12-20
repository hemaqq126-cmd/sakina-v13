package com.sakina.sakina

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.io.BufferedReader

/**
 * Home-screen widget: one ayah, the same one all day.
 *
 * The words come from the Quran the app already ships — the Tanzil file inside
 * `flutter_assets` — never from a list written into this file. The ayah is
 * picked from the date itself, so the widget shows the right one even if it
 * redraws at noon, and it needs no network and nothing else running.
 */
class AyahWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, build(context))
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        // a fresh day, a reboot, or a new install: draw it again
        when (intent.action) {
            ACTION_DISMISS -> {
                dismiss(context)
                refresh(context)
            }
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> refresh(context)
        }
    }

    companion object {
        const val ACTION_DISMISS = "com.sakina.sakina.DISMISS_AYAH"
        private const val PREFS = "sakina_ayah_widget"
        private const val KEY_DAY = "dismissed_day"

        private const val TEXT_ASSET = "flutter_assets/assets/quran/quran_uthmani.txt"
        private const val META_ASSET = "flutter_assets/assets/quran/quran-data.xml"
        const val TOTAL_AYAT = 6236

        private var names: List<String>? = null

        fun refresh(context: Context) {
            try {
                val manager = AppWidgetManager.getInstance(context) ?: return
                val ids = manager.getAppWidgetIds(
                    ComponentName(context, AyahWidgetProvider::class.java)
                )
                for (id in ids) {
                    manager.updateAppWidget(id, build(context))
                }
            } catch (_: Exception) {
            }
        }

        /** Which ayah belongs to a given day number: the same all day, new tomorrow. */
        fun indexForDay(day: Long): Int {
            val i = day % TOTAL_AYAT
            return if (i < 0) (i + TOTAL_AYAT).toInt() else i.toInt()
        }

        /** Days since the epoch in the phone's own time zone. */
        fun localDay(now: Long = System.currentTimeMillis()): Long {
            val cal = java.util.Calendar.getInstance()
            val offset = cal.get(java.util.Calendar.ZONE_OFFSET) +
                cal.get(java.util.Calendar.DST_OFFSET)
            // plain division on purpose: Math.floorDiv needs API 24, and these
            // values are positive anyway
            return (now + offset) / 86_400_000L
        }

        /** He read it and tapped the ×: nothing draws again until tomorrow. */
        fun dismiss(context: Context) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putLong(KEY_DAY, localDay())
                .apply()
        }

        fun dismissedToday(context: Context): Boolean =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getLong(KEY_DAY, Long.MIN_VALUE) == localDay()

        private fun build(context: Context): RemoteViews {
            if (dismissedToday(context)) {
                val blank = RemoteViews(context.packageName, R.layout.sakina_ayah_widget_blank)
                try {
                    val open = Intent(context, MainActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    blank.setOnClickPendingIntent(
                        R.id.a_root,
                        PendingIntent.getActivity(
                            context, 8, open,
                            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                        )
                    )
                } catch (_: Exception) {
                }
                return blank
            }
            val views = RemoteViews(context.packageName, R.layout.sakina_ayah_widget)
            val ayah = today(context)
            if (ayah != null) {
                views.setTextViewText(R.id.a_text, ayah.text)
                views.setTextViewText(
                    R.id.a_ref,
                    "سورة ${ayah.surahName} · آية ${arabicDigits(ayah.ayah)}"
                )
            }
            try {
                val open = Intent(context, MainActivity::class.java).apply {
                    putExtra("surah", ayah?.surah ?: 1)
                    putExtra("ayah", ayah?.ayah ?: 1)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                views.setOnClickPendingIntent(
                    R.id.a_root,
                    PendingIntent.getActivity(context, 7, open, flags)
                )
                val close = Intent(context, AyahWidgetProvider::class.java)
                    .setAction(ACTION_DISMISS)
                views.setOnClickPendingIntent(
                    R.id.a_close,
                    PendingIntent.getBroadcast(context, 9, close, flags)
                )
            } catch (_: Exception) {
            }
            return views
        }

        data class Ayah(val surah: Int, val ayah: Int, val surahName: String, val text: String)

        /** Today's ayah, read out of the bundled mushaf. Null if the asset is unreadable. */
        fun today(context: Context): Ayah? = ayahAt(context, indexForDay(localDay()))

        fun ayahAt(context: Context, index: Int): Ayah? {
            return try {
                context.assets.open(TEXT_ASSET).use { stream ->
                    val reader = BufferedReader(stream.reader())
                    var seen = 0
                    var line = reader.readLine()
                    while (line != null) {
                        val trimmed = line.trim()
                        if (trimmed.isNotEmpty() && !trimmed.startsWith("#")) {
                            if (seen == index) {
                                val first = trimmed.indexOf('|')
                                val second = if (first >= 0) trimmed.indexOf('|', first + 1) else -1
                                if (first > 0 && second > first) {
                                    val surah = trimmed.substring(0, first).toIntOrNull() ?: return null
                                    val ayah = trimmed.substring(first + 1, second).toIntOrNull() ?: return null
                                    var text = trimmed.substring(second + 1).trim()
                                    if (ayah == 1 && surah != 1 && surah != 9) {
                                        text = stripBasmala(text)
                                    }
                                    return Ayah(surah, ayah, surahName(context, surah), text)
                                }
                                return null
                            }
                            seen++
                        }
                        line = reader.readLine()
                    }
                    null
                }
            } catch (_: Exception) {
                null
            }
        }

        /** The basmala is glued to ayah 1 in this edition; the widget shows it once. */
        private fun stripBasmala(text: String): String {
            val words = text.split(" ")
            return if (words.size > 4) words.drop(4).joinToString(" ").trim() else text
        }

        private fun surahName(context: Context, surah: Int): String {
            names?.let { list -> return list.getOrElse(surah - 1) { "" } }
            val list = ArrayList<String>()
            try {
                val xml = context.assets.open(META_ASSET).use {
                    it.readBytes().toString(Charsets.UTF_8)
                }
                val re = Regex("<sura index=\"(\\d+)\"[^>]*name=\"([^\"]+)\"")
                val found = HashMap<Int, String>()
                for (m in re.findAll(xml)) {
                    val i = m.groupValues[1].toIntOrNull() ?: continue
                    found[i] = m.groupValues[2]
                }
                for (i in 1..114) list.add(found[i] ?: "")
            } catch (_: Exception) {
            }
            names = list
            return list.getOrElse(surah - 1) { "" }
        }

        private const val AR = "٠١٢٣٤٥٦٧٨٩"

        fun arabicDigits(n: Int): String =
            n.toString().map { c -> if (c in '0'..'9') AR[c - '0'] else c }.joinToString("")
    }
}
