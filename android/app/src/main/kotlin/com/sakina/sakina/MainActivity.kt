package com.sakina.sakina

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.media.AudioAttributes
import android.media.SoundPool
import android.net.Uri
import android.os.Build
import android.view.KeyEvent
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {

    private val channelName = "sakina/native"
    companion object {
        /** Set when the home-screen ayah widget is tapped, read by Flutter once. */
        var pendingAyah: String? = null
    }
    private var pendingLocation: MethodChannel.Result? = null
    private var soundPool: SoundPool? = null
    private var tapId = 0
    private val rnd = java.util.Random()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "locate" -> locate(result)
                    "exactAlarmGranted" -> result.success(exactAlarmGranted())
                    "openExactAlarmSettings" -> {
                        openExactAlarmSettings()
                        result.success(null)
                    }
                    "requestNotification" -> {
                        requestNotification()
                        result.success(null)
                    }
                    "scheduleAdhan" -> {
                        val at = call.argument<List<Number>>("at") ?: emptyList()
                        val labels = call.argument<List<String>>("labels") ?: emptyList()
                        val lines = call.argument<List<String>>("lines") ?: emptyList()
                        val notes = call.argument<List<String>>("notes") ?: emptyList()
                        schedule(at.map { it.toLong() }, labels, lines, notes)
                        result.success(null)
                    }
                    "cancelAdhan" -> {
                        cancelAll()
                        result.success(null)
                    }
                    "playAdhanNow" -> {
                        startAdhanService()
                        result.success(null)
                    }
                    "updateWidget" -> {
                        SakinaWidgetProvider.save(
                            this,
                            call.argument<String>("prayer") ?: "—",
                            call.argument<String>("time") ?: "",
                            call.argument<String>("count") ?: "0"
                        )
                        val ayah = call.argument<String>("ayah")
                        val ref = call.argument<String>("ayahRef")
                        if (ayah != null && ref != null) {
                            AyahWidgetProvider.saveVerse(this, ayah, ref)
                        }
                        SakinaWidgetProvider.refresh(this)
                        result.success(null)
                    }
                    "tapSound" -> {
                        playTap()
                        result.success(null)
                    }
                    "takeWidgetAyah" -> {
                        val a = pendingAyah
                        pendingAyah = null
                        result.success(a)
                    }
                    "canInstallPackages" -> result.success(canInstallPackages())
                    "openInstallSettings" -> {
                        openInstallSettings()
                        result.success(null)
                    }
                    "appSignerSha256" -> result.success(appSignerSha256())
                    "apkSignerSha256" -> {
                        val p = call.argument<String>("path")
                        result.success(if (p == null) null else apkSignerSha256(p))
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        result.success(if (path == null) false else installApk(path))
                    }
                    "stopAdhan" -> {
                        stopService(Intent(this, AdhanPlaybackService::class.java))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Volume-down stops the adhan while it is playing and this screen is in
     * front: the key is consumed, so the ring and media volume do not move.
     * Volume-up is untouched, and both keys go back to normal the moment the
     * adhan stops (the flag lives on the service) or he leaves this screen
     * (only a focused activity sees the key at all).
     *
     * What an app cannot do: intercept the key while the phone is locked or
     * another app is in front. There the notification's «إيقاف» action is the
     * way to stop the adhan.
     */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN &&
            AdhanPlaybackService.isPlaying
        ) {
            if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                stopService(Intent(this, AdhanPlaybackService::class.java))
            }
            return true // swallow press and release: no volume change
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        handleWidgetIntent(intent)
        try {
            AyahWidgetProvider.refresh(this)
        } catch (_: Exception) {
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleWidgetIntent(intent)
    }

    /// The ayah widget opens the mushaf at its ayah: the tap carries the
    /// reference, Flutter picks it up on the next frame.
    private fun handleWidgetIntent(intent: Intent?) {
        val s = intent?.getIntExtra("surah", 0) ?: 0
        val a = intent?.getIntExtra("ayah", 0) ?: 0
        if (s in 1..114 && a >= 1) {
            pendingAyah = "$s:$a"
            intent?.removeExtra("surah")
            intent?.removeExtra("ayah")
        }
    }

    // ---------------------------------------------------------------- updater

    /** Lowercase hex SHA-256 of a certificate's DER bytes. */
    private fun certSha256(bytes: ByteArray): String {
        val md = java.security.MessageDigest.getInstance("SHA-256")
        return md.digest(bytes).joinToString("") { String.format("%02x", it) }
    }

    /** The signing certificate of the copy that is running now. */
    private fun appSignerSha256(): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val info = packageManager.getPackageInfo(
                    packageName, PackageManager.GET_SIGNING_CERTIFICATES
                )
                info.signingInfo?.apkContentsSigners?.firstOrNull()
                    ?.toByteArray()?.let { certSha256(it) }
            } else {
                @Suppress("DEPRECATION")
                val info = packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
                @Suppress("DEPRECATION")
                info.signatures?.firstOrNull()?.toByteArray()?.let { certSha256(it) }
            }
        } catch (_: Exception) {
            null
        }
    }

    /**
     * The signing certificate of an APK file, read from the package archive
     * without installing it. Android only installs an update signed with the
     * same certificate as the installed app, so this is what decides whether
     * the download can go ahead at all.
     */
    private fun apkSignerSha256(path: String): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val info = packageManager.getPackageArchiveInfo(
                    path, PackageManager.GET_SIGNING_CERTIFICATES
                ) ?: return null
                info.signingInfo?.apkContentsSigners?.firstOrNull()
                    ?.toByteArray()?.let { certSha256(it) }
            } else {
                @Suppress("DEPRECATION")
                val info = packageManager.getPackageArchiveInfo(path, PackageManager.GET_SIGNATURES)
                    ?: return null
                @Suppress("DEPRECATION")
                info.signatures?.firstOrNull()?.toByteArray()?.let { certSha256(it) }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun canInstallPackages(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            packageManager.canRequestPackageInstalls()
        else true

    private fun openInstallSettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName")
                )
            )
        } catch (_: Exception) {
        }
    }

    /// Hands the downloaded APK to the system installer through a FileProvider.
    /// Returns false when it could not open, so the app can say one plain line.
    private fun installApk(path: String): Boolean {
        val file = java.io.File(path)
        if (!file.exists()) return false
        if (!canInstallPackages()) return false
        return try {
            val uri = androidx.core.content.FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    // ---------------------------------------------------------------- location

    private fun hasLocationPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    private fun locate(result: MethodChannel.Result) {
        if (!hasLocationPermission()) {
            pendingLocation = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION
                ),
                4101
            )
            return
        }
        result.success(readLocation())
    }

    private fun readLocation(): String? {
        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
        var best: Location? = null
        try {
            for (provider in lm.getProviders(true)) {
                val l = lm.getLastKnownLocation(provider) ?: continue
                if (best == null || l.time > best!!.time) best = l
            }
        } catch (_: SecurityException) {
            return null
        } catch (_: Exception) {
            return null
        }
        val loc = best ?: return null
        return "${loc.latitude},${loc.longitude}"
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 4101) {
            val r = pendingLocation
            pendingLocation = null
            r?.success(readLocation())
        }
    }

    // ------------------------------------------------------------- tap sound

    private fun ensureTapLoaded(): SoundPool? {
        val sp = soundPool ?: SoundPool.Builder()
            .setMaxStreams(4)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .build().also { soundPool = it }
        if (tapId == 0) {
            try {
                val f = java.io.File(cacheDir, "tap.wav")
                if (!f.exists() || f.length() < 100) {
                    assets.open("tap.wav").use { input ->
                        f.outputStream().use { output -> input.copyTo(output) }
                    }
                }
                tapId = sp.load(f.absolutePath, 1)
            } catch (_: Exception) {
            }
        }
        return sp
    }

    private fun playTap() {
        try {
            val sp = ensureTapLoaded() ?: return
            if (tapId == 0) return
            // A hair of pitch variation keeps two hundred taps from sounding
            // like a machine.
            val rate = 0.96f + rnd.nextFloat() * 0.08f
            sp.play(tapId, 0.62f, 0.62f, 1, 0, rate)
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        soundPool?.release()
        soundPool = null
        super.onDestroy()
    }

    // ------------------------------------------------------------ permissions

    private fun exactAlarmGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }

    private fun openExactAlarmSettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        try {
            startActivity(
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                    .setData(Uri.parse("package:$packageName"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (_: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
            } catch (_: Exception) {
            }
        }
    }

    private fun requestNotification() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) return
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            4102
        )
    }

    // ---------------------------------------------------------------- alarms

    private fun pendingIntent(at: Long, label: String, line: String, note: String): PendingIntent {
        val intent = Intent(this, AdhanAlarmReceiver::class.java).apply {
            putExtra("label", label)
            putExtra("line", line)
            putExtra("note", note)
            data = Uri.parse("sakina://adhan/$at")
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        val code = (at % Int.MAX_VALUE).toInt()
        return PendingIntent.getBroadcast(this, code, intent, flags)
    }

    private fun schedule(
        times: List<Long>,
        labels: List<String>,
        lines: List<String> = emptyList(),
        notes: List<String> = emptyList()
    ) {
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()

        // Keep the list so a reboot can put the alarms back.
        val store = JSONArray()
        for (i in times.indices) {
            if (times[i] <= now) continue
            store.put(
                JSONObject()
                    .put("at", times[i])
                    .put("label", labels.getOrNull(i) ?: "")
                    .put("line", lines.getOrNull(i) ?: "")
                    .put("note", notes.getOrNull(i) ?: "")
            )
        }
        getSharedPreferences("sakina_alarms", MODE_PRIVATE)
            .edit().putString("list", store.toString()).apply()

        setAlarms(store, am)
    }

    private fun setAlarms(store: JSONArray, am: AlarmManager) {
        val exact = exactAlarmGranted()
        for (i in 0 until store.length()) {
            val o = store.optJSONObject(i) ?: continue
            val at = o.optLong("at")
            val label = o.optString("label")
            val line = o.optString("line")
            val note = o.optString("note")
            if (at <= System.currentTimeMillis()) continue
            val pi = pendingIntent(at, label, line, note)
            try {
                if (exact) {
                    am.setAlarmClock(AlarmManager.AlarmClockInfo(at, pi), pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
                }
            } catch (_: SecurityException) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } catch (_: Exception) {
            }
        }
    }

    private fun cancelAll() {
        val prefs = getSharedPreferences("sakina_alarms", MODE_PRIVATE)
        val raw = prefs.getString("list", null)
        if (raw != null) {
            try {
                val store = JSONArray(raw)
                val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                for (i in 0 until store.length()) {
                    val o = store.optJSONObject(i) ?: continue
                    am.cancel(
                        pendingIntent(
                            o.optLong("at"),
                            o.optString("label"),
                            o.optString("line"),
                            o.optString("note")
                        )
                    )
                }
            } catch (_: Exception) {
            }
        }
        prefs.edit().putString("list", "[]").apply()
        stopService(Intent(this, AdhanPlaybackService::class.java))
    }

    private fun startAdhanService() {
        val intent = Intent(this, AdhanPlaybackService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }
}
