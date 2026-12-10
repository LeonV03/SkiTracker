package nl.skitracker.skitracker

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat

/**
 * Notifications that ask for attention during a recording, next to the quiet
 * live notification (RecordingNotification):
 * - battery saver was turned on (it stops the GPS with the screen off);
 * - "Ski je nog?" late in the day without runs (asked from Dart).
 */
object Alerts {
    private const val CHANNEL = "alerts"
    const val POWER_SAVE = 4712
    const val STILL_SKIING = 4713
    const val ACTION_KEEP_GOING = "nl.skitracker.action.KEEP_GOING"
    const val ACTION_STOP = "nl.skitracker.action.STOP"

    fun powerSaveOn(context: Context) {
        val settings = PendingIntent.getActivity(
            context, 10,
            Intent(Settings.ACTION_BATTERY_SAVER_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val text = "Je GPS kan stoppen als je scherm uit gaat. Zet de spaarstand uit voor een goede opname."
        notify(
            context, POWER_SAVE,
            builder(context)
                .setContentTitle("Spaarstand staat aan")
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setContentIntent(settings)
                .addAction(0, "Spaarstand uitzetten", settings),
        )
    }

    fun askStillSkiing(context: Context) {
        val text = "Je hebt al een half uur geen run of lift gehad. Stop de opname als je klaar bent, dan spaar je je accu."
        notify(
            context, STILL_SKIING,
            builder(context)
                .setContentTitle("Ben je nog aan het skiën?")
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setContentIntent(openApp(context))
                .addAction(0, "Ja, doorgaan", broadcast(context, ACTION_KEEP_GOING, 11))
                .addAction(0, "Stop opname", broadcast(context, ACTION_STOP, 12)),
        )
    }

    fun cancel(context: Context, id: Int) {
        context.getSystemService(NotificationManager::class.java).cancel(id)
    }

    private fun builder(context: Context): NotificationCompat.Builder {
        ensureChannel(context)
        return NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_recording)
            .setColor(0xFF38BDF8.toInt())
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
    }

    private fun notify(context: Context, id: Int, b: NotificationCompat.Builder) {
        try {
            context.getSystemService(NotificationManager::class.java).notify(id, b.build())
        } catch (e: SecurityException) {
            // No notification permission: nothing to show.
        }
    }

    private fun openApp(context: Context): PendingIntent = PendingIntent.getActivity(
        context, 13,
        Intent(context, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun broadcast(context: Context, action: String, code: Int): PendingIntent = PendingIntent.getBroadcast(
        context, code,
        Intent(context, RecordingActionReceiver::class.java).setAction(action),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CHANNEL) != null) return
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL, "Waarschuwingen", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Spaarstand aan, of de vraag of je nog aan het skiën bent"
            },
        )
    }
}
