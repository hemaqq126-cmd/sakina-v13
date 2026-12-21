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
 *
 * v1.4.8: he asked for the card he sees inside the app — «قَدْ أَفْلَحَ مَن
 * تَزَكَّىٰ» with its reference — on the launcher, instead of a blank square.
 * The verse is looked up by surah and ayah in that same file, so not a letter
 * of it is typed here.
 */
class AyahWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(
                id,
                verseCard(context, R.layout.sakina_ayah_widget, withClose = true)
            )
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
        private const val META_ASSET = "flutter_assets/assets/quran/quran_data.xml"
        private const val META_ASSET_ALT = "flutter_assets/assets/quran/quran-data.xml"
        const val TOTAL_AYAT = 6236

        /** The verse the card carries: Al-A'la 14. */
        const val VERSE_SURAH = 87
        const val VERSE_AYAH = 14

        private var names: List<String>? = null

        fun refresh(context: Context) {
            try {
                val manager = AppWidgetManager.getInstance(context) ?: return
                for (cls in arrayOf(
                    AyahWidgetProvider::class.java,
                    SakinaWidgetProvider::class.java
                )) {
                    val ids = manager.getAppWidgetIds(ComponentName(context, cls))
                    for (id in ids) {
                        val layout = if (cls == AyahWidgetProvider::class.java)
                            R.layout.sakina_ayah_widget else R.layout.sakina_widget
                        val close = cls == AyahWidgetProvider::class.java
                        manager.updateAppWidget(id, verseCard(context, layout, close))
                    }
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

        /**
         * The verse card both widgets draw: the ayah in gold on the deep
         * emerald, its surah and ayah under it, the whole card opening the app.
         */
        fun verseCard(context: Context, layoutId: Int, withClose: Boolean): RemoteViews {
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
            val views = RemoteViews(context.packageName, layoutId)
            val ayah = verse(context)
            if (ayah != null) {
                views.setTextViewText(R.id.a_text, ayah.text)
                views.setTextViewText(
                    R.id.a_ref,
                    "سورة ${ayah.surahName} · آية ${arabicDigits(ayah.ayah)}"
                )
            }
            try {
                val open = Intent(context, MainActivity::class.java).apply {
                    putExtra("surah", ayah?.surah ?: VERSE_SURAH)
                    putExtra("ayah", ayah?.ayah ?: VERSE_AYAH)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                views.setOnClickPendingIntent(
                    R.id.a_root,
                    PendingIntent.getActivity(context, 7, open, flags)
                )
                if (withClose) {
                    val close = Intent(context, AyahWidgetProvider::class.java)
                        .setAction(ACTION_DISMISS)
                    views.setOnClickPendingIntent(
                        R.id.a_close,
                        PendingIntent.getBroadcast(context, 9, close, flags)
                    )
                }
            } catch (_: Exception) {
            }
            return views
        }

        data class Ayah(val surah: Int, val ayah: Int, val surahName: String, val text: String)

        /** Today's ayah, read out of the bundled mushaf. Null if the asset is unreadable. */
        fun today(context: Context): Ayah? = ayahAt(context, indexForDay(localDay()))

        /** The fixed verse the card carries, read out of the bundled mushaf. */
        fun verse(context: Context): Ayah? = ayahByRef(context, VERSE_SURAH, VERSE_AYAH)

        fun ayahAt(context: Context, index: Int): Ayah? {
            return read(context, index, -1, -1)
        }

        fun ayahByRef(context: Context, surah: Int, ayah: Int): Ayah? {
            return read(context, -1, surah, ayah)
        }

        /**
         * Read one ayah out of the bundled file: either the nth ayah (byIndex)
         * or the one with a given surah and ayah number.
         */
        private fun read(context: Context, byIndex: Int, surahWanted: Int, ayahWanted: Int): Ayah? {
            return try {
                context.assets.open(TEXT_ASSET).use { stream ->
                    val reader = BufferedReader(stream.reader())
                    var seen = 0
                    var line = reader.readLine()
                    while (line != null) {
                        val trimmed = line.trim()
                        if (trimmed.isNotEmpty() && !trimmed.startsWith("#")) {
                            val first = trimmed.indexOf('|')
                            val second = if (first >= 0) trimmed.indexOf('|', first + 1) else -1
                            val byRef = surahWanted > 0 && first > 0 && second > first &&
                                trimmed.substring(0, first).toIntOrNull() == surahWanted &&
                                trimmed.substring(first + 1, second).toIntOrNull() == ayahWanted
                            if (byRef || (surahWanted <= 0 && seen == byIndex)) {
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
                val xml = try {
                    context.assets.open(META_ASSET).use { it.readBytes().toString(Charsets.UTF_8) }
                } catch (_: Exception) {
                    context.assets.open(META_ASSET_ALT).use { it.readBytes().toString(Charsets.UTF_8) }
                }
                // a space before name=, so ename="The Most High" cannot match first
                val re = Regex("<sura index=\"(\\d+)\"[^>]*?\\sname=\"([^\"]+)\"")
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
