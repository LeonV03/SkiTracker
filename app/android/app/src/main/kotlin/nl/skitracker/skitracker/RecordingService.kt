package nl.skitracker.skitracker

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

/** What the notification shows; built in Dart (recording_notification.dart). */
data class RecordingContent(
    val title: String,
    val text: String,
    val bigText: String,
    val paused: Boolean,
    /** Wall-clock time (ms) at which the recording clock would read 0:00; null hides the clock. */
    val clockBaseMs: Long?,
) {
    companion object {
        fun from(args: Any?): RecordingContent {
            val m = args as? Map<*, *> ?: emptyMap<String, Any>()
            return RecordingContent(
                title = m["title"] as? String ?: "SkiTracker",
                text = m["text"] as? String ?: "",
                bigText = m["bigText"] as? String ?: "",
                paused = m["paused"] as? Boolean ?: false,
                clockBaseMs = (m["clockBaseMs"] as? Number)?.toLong(),
            )
        }
    }
}

/**
 * Foreground service (type location) that runs while a recording is going or
 * paused. It keeps the process, and with it the Flutter engine and the GPS,
 * alive after the app is swiped away, and shows the live notification.
 */
class RecordingService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    /** Battery saver turned on during a recording: warn (docs/BATTERIJ.md). */
    private val powerSaveReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (DeviceChannel.isPowerSaveMode(context)) {
                Alerts.powerSaveOn(context)
            } else {
                Alerts.cancel(context, Alerts.POWER_SAVE)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        ContextCompat.registerReceiver(
            this, powerSaveReceiver,
            IntentFilter(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val content = current
        if (content == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        val notification = RecordingNotification.build(this, content)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(RecordingNotification.ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
            } else {
                startForeground(RecordingNotification.ID, notification)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Could not start the recording service", e)
            running = false
            stopSelf()
        }
        // Without the Flutter engine there is nothing to record, so no restart.
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // The app was swiped away: keep recording.
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        running = false
        unregisterReceiver(powerSaveReceiver)
        Alerts.cancel(this, Alerts.POWER_SAVE)
        Alerts.cancel(this, Alerts.STILL_SKIING)
        super.onDestroy()
    }

    companion object {
        private const val TAG = "SkiTrackerRecording"
        private var current: RecordingContent? = null
        private var running = false

        fun show(context: Context, content: RecordingContent) {
            current = content
            if (!running) {
                try {
                    ContextCompat.startForegroundService(context, Intent(context, RecordingService::class.java))
                    running = true
                } catch (e: Exception) {
                    // E.g. started from the background on Android 12+.
                    Log.e(TAG, "Could not start the recording service", e)
                }
            } else {
                val nm = context.getSystemService(NotificationManager::class.java)
                nm.notify(RecordingNotification.ID, RecordingNotification.build(context, content))
            }
        }

        fun hide(context: Context) {
            current = null
            running = false
            context.stopService(Intent(context, RecordingService::class.java))
        }
    }
}

/** Builds the notification: speed, km, clock and a pause/resume button. */
object RecordingNotification {
    const val ID = 4711
    private const val CHANNEL = "recording"
    const val ACTION_PAUSE = "nl.skitracker.action.PAUSE"
    const val ACTION_RESUME = "nl.skitracker.action.RESUME"

    fun build(context: Context, c: RecordingContent): Notification {
        ensureChannel(context)
        val open = Intent(context, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
        val openIntent = PendingIntent.getActivity(
            context, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val action = if (c.paused) ACTION_RESUME else ACTION_PAUSE
        val actionIntent = PendingIntent.getBroadcast(
            context,
            if (c.paused) 2 else 1,
            Intent(context, RecordingActionReceiver::class.java).setAction(action),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        val b = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_recording)
            .setContentTitle(c.title)
            .setContentText(c.text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(c.bigText))
            .setContentIntent(openIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setColor(0xFF38BDF8.toInt())
            .addAction(
                if (c.paused) android.R.drawable.ic_media_play else android.R.drawable.ic_media_pause,
                if (c.paused) "Hervatten" else "Pauze",
                actionIntent,
            )
        val base = c.clockBaseMs
        if (base != null) {
            // Android ticks the clock itself; no updates needed for it.
            b.setWhen(base).setShowWhen(true).setUsesChronometer(true)
        } else {
            b.setShowWhen(false)
        }
        return b.build()
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CHANNEL) != null) return
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL, "Opname", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Snelheid, afstand en tijd tijdens een opname"
                setShowBadge(false)
            },
        )
    }
}

/** The Pause / Hervatten button in the notification, and the "Ski je nog?" answers. */
class RecordingActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            RecordingNotification.ACTION_PAUSE -> RecordingChannel.send("pause")
            RecordingNotification.ACTION_RESUME -> RecordingChannel.send("resume")
            Alerts.ACTION_KEEP_GOING -> {
                Alerts.cancel(context, Alerts.STILL_SKIING)
                RecordingChannel.send("keepGoing")
            }
            Alerts.ACTION_STOP -> {
                Alerts.cancel(context, Alerts.STILL_SKIING)
                RecordingChannel.send("stop")
            }
        }
    }
}
