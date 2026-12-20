package com.sakina.sakina

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.BroadcastReceiver
import android.content.IntentFilter
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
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
                        // Media, not alarm: the phone's volume keys drive this
                        // stream, which is what lets volume-down stop the adhan
                        // while the phone is locked.
                        .setUsage(AudioAttributes.USAGE_MEDIA)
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
            watchVolumeKey()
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

    /**
     * The physical volume keys never reach a background app, and a locked phone
     * sends them nowhere. So we do not listen for the key: we listen for the
     * system's own volume change on the stream the adhan plays on, and a drop
     * stops playback. That works locked, from another app, and on any launcher.
     *
     * Guards against misfires: the broadcast says which stream changed and what
     * its new value is, so a headset, a ringer change or any other stream is
     * ignored; the baseline is taken a moment after playback starts, so a
     * stream that was already low is not read as "he turned it down".
     */
    private var volumeReceiver: BroadcastReceiver? = null
    private var lastVolume = -1

    private fun watchVolumeKey() {
        if (volumeReceiver != null) return
        val am = getSystemService(AUDIO_SERVICE) as AudioManager
        val handler = Handler(Looper.getMainLooper())
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: android.content.Context?, intent: Intent?) {
                if (intent?.action != AudioManager.VOLUME_CHANGED_ACTION) return
                val stream = intent.getIntExtra(AudioManager.EXTRA_VOLUME_STREAM_TYPE, -1)
                if (stream != AudioManager.STREAM_MUSIC) return
                val now = intent.getIntExtra(AudioManager.EXTRA_VOLUME_STREAM_VALUE, -1)
                if (now < 0) return
                val was = lastVolume
                lastVolume = now
                if (was > 0 && now < was) stopSelf()
            }
        }
        volumeReceiver = receiver
        try {
            registerReceiver(receiver, IntentFilter(AudioManager.VOLUME_CHANGED_ACTION))
        } catch (_: Exception) {
            volumeReceiver = null
            return
        }
        // baseline after the stream has settled, so an already-low volume or a
        // headset that connects at start is not mistaken for a key press
        handler.postDelayed({
            try {
                lastVolume = am.getStreamVolume(AudioManager.STREAM_MUSIC)
            } catch (_: Exception) {
            }
        }, 900)
    }

    private fun stopWatchingVolume() {
        val r = volumeReceiver ?: return
        volumeReceiver = null
        lastVolume = -1
        try {
            unregisterReceiver(r)
        } catch (_: Exception) {
        }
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
        stopWatchingVolume()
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
