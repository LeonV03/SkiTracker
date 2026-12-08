package nl.skitracker.skitracker

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService

/**
 * Sends the recording to the Galaxy Watch app (android/wear) over the Wear OS
 * Data Layer (Bluetooth, via Google Play services). Same moments as the
 * notification: at most every 5 s, every 30 s when standing still.
 *
 * Both apps must have the same applicationId and the same signing key.
 */
object WatchLink {
    const val DATA_PATH = "/skitracker/recording"
    const val PAUSE_PATH = "/skitracker/pause"
    const val RESUME_PATH = "/skitracker/resume"
    private const val TAG = "SkiTrackerWatch"

    fun send(context: Context, args: Any?) {
        val m = args as? Map<*, *> ?: return
        val w = m["watch"] as? Map<*, *> ?: emptyMap<String, Any>()
        put(context) { d ->
            d.putBoolean("active", true)
            d.putBoolean("paused", m["paused"] as? Boolean ?: false)
            d.putString("speed", w["speed"] as? String ?: "–")
            d.putString("distance", w["distance"] as? String ?: "")
            d.putInt("runs", (w["runs"] as? Number)?.toInt() ?: 0)
            d.putString("top", w["top"] as? String ?: "")
            d.putString("down", w["down"] as? String ?: "")
            d.putString("where", w["where"] as? String ?: "")
            d.putLong("elapsedMs", (w["elapsedMs"] as? Number)?.toLong() ?: 0L)
            d.putLong("clockBaseMs", (m["clockBaseMs"] as? Number)?.toLong() ?: -1L)
        }
    }

    fun clear(context: Context) = put(context) { d -> d.putBoolean("active", false) }

    private fun put(context: Context, fill: (com.google.android.gms.wearable.DataMap) -> Unit) {
        try {
            val req = PutDataMapRequest.create(DATA_PATH)
            fill(req.dataMap)
            // Always a change, so the watch hears about every update.
            req.dataMap.putLong("sentAt", System.currentTimeMillis())
            Wearable.getDataClient(context.applicationContext)
                .putDataItem(req.asPutDataRequest().setUrgent())
                .addOnFailureListener { Log.d(TAG, "No watch: ${it.message}") }
        } catch (e: Exception) {
            // No Google Play services or no Wear OS: nothing to do.
            Log.d(TAG, "Watch link unavailable", e)
        }
    }
}

/** The Pause / Hervatten button on the watch. */
class WatchMessageService : WearableListenerService() {
    override fun onMessageReceived(event: MessageEvent) {
        val method = when (event.path) {
            WatchLink.PAUSE_PATH -> "pause"
            WatchLink.RESUME_PATH -> "resume"
            else -> return
        }
        // The method channel must be used on the main thread.
        Handler(Looper.getMainLooper()).post { RecordingChannel.send(method) }
    }
}
