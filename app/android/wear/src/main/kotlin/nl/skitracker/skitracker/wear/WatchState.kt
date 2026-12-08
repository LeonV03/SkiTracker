package nl.skitracker.skitracker.wear

import android.content.Context
import android.net.Uri
import com.google.android.gms.wearable.DataMap
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.Wearable

/** The recording as the phone last sent it (WatchLink.kt in the phone app). */
data class WatchState(
    val active: Boolean = false,
    val paused: Boolean = false,
    val speed: String = "–",
    val distance: String = "",
    val runs: Int = 0,
    val top: String = "",
    val down: String = "",
    val where: String = "",
    val elapsedMs: Long = 0,
    /** Phone time at which the clock read 0:00; -1 while paused. */
    val clockBaseMs: Long = -1,
    val sentAt: Long = 0,
) {
    /** Recording time now. */
    fun elapsedNow(now: Long = System.currentTimeMillis()): Long =
        if (!paused && clockBaseMs > 0) now - clockBaseMs else elapsedMs

    /** Top speed as a number ("87 km/u" → 87), or null when there is none yet. */
    fun topKmh(): Int? = top.takeWhile { it.isDigit() }.toIntOrNull()?.takeIf { it > 0 }

    /** Data older than 2 minutes while recording: the phone is out of reach. */
    fun stale(now: Long = System.currentTimeMillis()): Boolean =
        active && !paused && sentAt > 0 && now - sentAt > 120_000

    companion object {
        const val DATA_PATH = "/skitracker/recording"
        const val PAUSE_PATH = "/skitracker/pause"
        const val RESUME_PATH = "/skitracker/resume"
        private const val PREFS = "watch_state"

        fun from(d: DataMap) = WatchState(
            active = d.getBoolean("active", false),
            paused = d.getBoolean("paused", false),
            speed = d.getString("speed", "–"),
            distance = d.getString("distance", ""),
            runs = d.getInt("runs", 0),
            top = d.getString("top", ""),
            down = d.getString("down", ""),
            where = d.getString("where", ""),
            elapsedMs = d.getLong("elapsedMs", 0),
            clockBaseMs = d.getLong("clockBaseMs", -1),
            sentAt = d.getLong("sentAt", 0),
        )

        /** The last state, kept on the watch so the tile can draw it any time. */
        fun load(context: Context): WatchState {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            return WatchState(
                active = p.getBoolean("active", false),
                paused = p.getBoolean("paused", false),
                speed = p.getString("speed", "–") ?: "–",
                distance = p.getString("distance", "") ?: "",
                runs = p.getInt("runs", 0),
                top = p.getString("top", "") ?: "",
                down = p.getString("down", "") ?: "",
                where = p.getString("where", "") ?: "",
                elapsedMs = p.getLong("elapsedMs", 0),
                clockBaseMs = p.getLong("clockBaseMs", -1),
                sentAt = p.getLong("sentAt", 0),
            )
        }

        fun save(context: Context, s: WatchState) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("active", s.active)
                .putBoolean("paused", s.paused)
                .putString("speed", s.speed)
                .putString("distance", s.distance)
                .putInt("runs", s.runs)
                .putString("top", s.top)
                .putString("down", s.down)
                .putString("where", s.where)
                .putLong("elapsedMs", s.elapsedMs)
                .putLong("clockBaseMs", s.clockBaseMs)
                .putLong("sentAt", s.sentAt)
                .apply()
        }

        /** Asks the Data Layer for the latest state (after a restart of the watch app). */
        fun fetch(context: Context, done: (WatchState) -> Unit) {
            Wearable.getDataClient(context)
                .getDataItems(Uri.Builder().scheme("wear").path(DATA_PATH).build())
                .addOnSuccessListener { items ->
                    val latest = items.map { WatchState.from(DataMapItem.fromDataItem(it).dataMap) }
                        .maxByOrNull { it.sentAt }
                    items.release()
                    if (latest != null) {
                        save(context, latest)
                        done(latest)
                    }
                }
        }

        /** Pause or resume on the phone. */
        fun sendToPhone(context: Context, path: String) {
            val app = context.applicationContext
            Wearable.getNodeClient(app).connectedNodes.addOnSuccessListener { nodes ->
                for (node in nodes) Wearable.getMessageClient(app).sendMessage(node.id, path, ByteArray(0))
            }
        }

        fun hoursMinutes(ms: Long): String {
            val m = ms / 60_000
            val h = m / 60
            return if (h == 0L) "${m}m" else "${h}u ${(m % 60).toString().padStart(2, '0')}m"
        }
    }
}
