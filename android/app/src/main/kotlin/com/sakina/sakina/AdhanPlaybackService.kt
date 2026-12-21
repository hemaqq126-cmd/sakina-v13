package com.sakina.sakina

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.database.ContentObserver
import android.media.AudioFocusRequest
import android.provider.Settings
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
            holdAudioFocus()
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
     * sends them nowhere. So we do not listen for the key: we watch the streams
     * the keys actually move (media, and the ring stream on phones that route
     * the key there) while the adhan plays, and the first drop after playback
     * starts stops it. That works locked, from another app, and on any launcher.
     *
     * Public API only: Settings.System.getUriFor takes the settings name as a
     * String, so "volume_music" / "volume_ring" are passed literally.
     */
    private var musicObserver: ContentObserver? = null
    private var ringObserver: ContentObserver? = null
    private var lastMusic = -1
    private var lastRing = -1
    private var stopping = false

    private fun watchVolumeKey() {
        if (musicObserver != null) return
        val am = getSystemService(AUDIO_SERVICE) as AudioManager
        val handler = Handler(Looper.getMainLooper())

        fun read(stream: Int): Int = try {
            am.getStreamVolume(stream)
        } catch (_: Exception) {
            -1
        }

        musicObserver = object : ContentObserver(handler) {
            override fun onChange(selfChange: Boolean) {
                val now = read(AudioManager.STREAM_MUSIC)
                if (now < 0) return
                val was = lastMusic
                lastMusic = now
                if (was > 0 && now < was) stopFromKey()
            }
        }
        ringObserver = object : ContentObserver(handler) {
            override fun onChange(selfChange: Boolean) {
                val now = read(AudioManager.STREAM_RING)
                if (now < 0) return
                val was = lastRing
                lastRing = now
                if (was > 0 && now < was) stopFromKey()
            }
        }
        try {
            contentResolver.registerContentObserver(
                Settings.System.getUriFor("volume_music"), false, musicObserver!!
            )
            contentResolver.registerContentObserver(
                Settings.System.getUriFor("volume_ring"), false, ringObserver!!
            )
        } catch (_: Exception) {
        }
        // baseline once the streams have settled: an already-low volume or a
        // headset that connects at start is not a key press
        handler.postDelayed({
            lastMusic = read(AudioManager.STREAM_MUSIC)
            lastRing = read(AudioManager.STREAM_RING)
        }, 1000)
    }

    /** Stops once, whichever stream moved first. */
    private fun stopFromKey() {
        if (stopping) return
        stopping = true
        stopSelf()
    }

    private fun stopWatchingVolume() {
        val m = musicObserver
        val r = ringObserver
        musicObserver = null
        ringObserver = null
        lastMusic = -1
        lastRing = -1
        try {
            if (m != null) contentResolver.unregisterContentObserver(m)
        } catch (_: Exception) {
        }
        try {
            if (r != null) contentResolver.unregisterContentObserver(r)
        } catch (_: Exception) {
        }
    }

    /**
     * Holds audio focus on the media stream so the volume keys act on the adhan
     * rather than on the ring stream on phones that route them that way.
     */
    private var focusRequest: AudioFocusRequest? = null

    private val focusListener = AudioManager.OnAudioFocusChangeListener { }

    private fun holdAudioFocus() {
        val am = getSystemService(AUDIO_SERVICE) as AudioManager
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
                val req = AudioFocusRequest
                    .Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(attrs)
                    .setOnAudioFocusChangeListener(focusListener)
                    .build()
                focusRequest = req
                am.requestAudioFocus(req)
            } else {
                am.requestAudioFocus(
                    focusListener,
                    AudioManager.STREAM_MUSIC,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
                )
            }
        } catch (_: Exception) {
        }
    }

    private fun releaseAudioFocus() {
        val am = getSystemService(AUDIO_SERVICE) as AudioManager
        try {
            val req = focusRequest
            if (req != null) {
                am.abandonAudioFocusRequest(req)
            } else {
                am.abandonAudioFocus(focusListener)
            }
        } catch (_: Exception) {
        }
        focusRequest = null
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
        releaseAudioFocus()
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
