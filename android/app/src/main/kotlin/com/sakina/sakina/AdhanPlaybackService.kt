package com.sakina.sakina

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.audiofx.LoudnessEnhancer
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Plays the bundled adhan through the phone's speaker when a prayer alarm
 * fires, and stops itself when the recording ends.
 */
class AdhanPlaybackService : Service() {

    companion object {
        const val ACTION_STOP = "com.sakina.sakina.STOP_ADHAN"

        /**
         * True while the recording is actually running. The adhan screen reads
         * it to decide whether the volume-down key means "stop the adhan".
         */
        @Volatile
        var isPlaying: Boolean = false
            private set
        private const val CHANNEL_ID = "adhan"
        private const val NOTIF_ID = 7301
        private const val ASSET = "adhan.ogg"
    }

    private var player: MediaPlayer? = null
    private var enhancer: LoudnessEnhancer? = null
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }
        val label = intent?.getStringExtra("label").orEmpty()
        val line = intent?.getStringExtra("line").orEmpty()
        val note = intent?.getStringExtra("note").orEmpty()
        val title = if (label.isEmpty()) "الأذان" else "أذان $label"
        startForeground(NOTIF_ID, buildNotification(title, line, note))
        isPlaying = true
        play()
        return START_NOT_STICKY
    }

    private fun play() {
        if (player != null) return
        try {
            val file = prepareAsset()
            player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
                setDataSource(file.absolutePath)
                setOnCompletionListener { stopSelf() }
                setOnErrorListener { _, _, _ ->
                    stopSelf()
                    true
                }
                prepare()
                start()
            }
            // +2 dB on top of a master that peaks at -2.2 dBFS: louder, and
            // still under 0 dBFS so it cannot clip the phone speaker.
            try {
                enhancer = LoudnessEnhancer(player!!.audioSessionId).apply {
                    setTargetGain(200)
                    enabled = true
                }
            } catch (_: Exception) {
            }
            holdWakeLock()
        } catch (_: Exception) {
            stopSelf()
        }
    }

    /** Copies the bundled adhan out of the APK once, because MediaPlayer
     *  cannot stream a compressed asset. */
    private fun prepareAsset(): java.io.File {
        val out = java.io.File(cacheDir, ASSET)
        if (out.exists() && out.length() > 1000) return out
        assets.open(ASSET).use { input ->
            out.outputStream().use { output -> input.copyTo(output) }
        }
        return out
    }

    private fun holdWakeLock() {
        try {
            val pm = getSystemService(POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "sakina:adhan")
            wakeLock?.acquire(6 * 60 * 1000L)
        } catch (_: Exception) {
        }
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "الأذان",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "بيبان وقت الأذان وفيه زرار للإيقاف"
            setSound(null, null)
            enableVibration(false)
        }
        nm.createNotificationChannel(channel)
    }

    private fun buildNotification(title: String, line: String, note: String): Notification {
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M)
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            else PendingIntent.FLAG_UPDATE_CURRENT
        )
        val stop = PendingIntent.getService(
            this,
            1,
            Intent(this, AdhanPlaybackService::class.java).setAction(ACTION_STOP),
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M)
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            else PendingIntent.FLAG_UPDATE_CURRENT
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(this, CHANNEL_ID)
        else
            Notification.Builder(this)
        // First line: the prayer and its time. Under it: the reminder Flutter
        // passed in, taken from the bundled adhkar data with its own reference.
        // Nothing is written here by hand.
        val first = if (line.isEmpty()) title else line
        val big = if (note.isEmpty()) first else first + "\n" + note
        return builder
            .setContentTitle(title)
            .setContentText(first)
            .setStyle(Notification.BigTextStyle().bigText(big))
            .setSmallIcon(android.R.drawable.ic_lock_silent_mode_off)
            .setContentIntent(open)
            .addAction(Notification.Action.Builder(null, "إيقاف", stop).build())
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
    }

    override fun onDestroy() {
        isPlaying = false
        try {
            enhancer?.enabled = false
            enhancer?.release()
        } catch (_: Exception) {
        }
        enhancer = null
        try {
            player?.stop()
        } catch (_: Exception) {
        }
        try {
            player?.release()
        } catch (_: Exception) {
        }
        player = null
        try {
            wakeLock?.release()
        } catch (_: Exception) {
        }
        wakeLock = null
        super.onDestroy()
    }
}
