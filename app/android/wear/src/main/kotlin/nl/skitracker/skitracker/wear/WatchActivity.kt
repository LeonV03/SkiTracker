package nl.skitracker.skitracker.wear

import android.app.Activity
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import com.google.android.gms.wearable.DataClient
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.Wearable

/**
 * The watch screen: live speed, distance, time and the day, with a
 * Pauze / Hervatten button. Live only while the screen is open.
 */
class WatchActivity : Activity(), DataClient.OnDataChangedListener {
    private lateinit var where: TextView
    private lateinit var speed: TextView
    private lateinit var unit: TextView
    private lateinit var topSpeed: TextView
    private lateinit var distance: TextView
    private lateinit var totals: TextView
    private lateinit var button: TextView
    private var state = WatchState()
    private val ticker = Handler(Looper.getMainLooper())
    private val tick = object : Runnable {
        override fun run() {
            render()
            ticker.postDelayed(this, 1000)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        where = text(14f, SOFT)
        speed = text(52f, Color.WHITE, bold = true)
        unit = text(14f, SOFT)
        topSpeed = text(22f, TOP, bold = true)
        distance = text(18f, Color.WHITE, bold = true)
        totals = text(13f, SOFT)
        button = text(16f, Color.BLACK, bold = true).apply {
            setPadding(dp(22), dp(8), dp(22), dp(8))
            background = GradientDrawable().apply {
                cornerRadius = dp(22).toFloat()
                setColor(ACCENT)
            }
            setOnClickListener { onButton() }
        }
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            // Round screen: keep text away from the edge.
            setPadding(dp(28), dp(30), dp(28), dp(30))
            listOf(where, speed, unit, topSpeed, distance, totals).forEach { addView(it) }
            addView(button, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(10) })
        }
        setContentView(ScrollView(this).apply {
            setBackgroundColor(Color.BLACK)
            isFillViewport = true
            addView(column)
        })
        state = WatchState.load(this)
        render()
    }

    override fun onResume() {
        super.onResume()
        Wearable.getDataClient(this).addListener(this)
        WatchState.fetch(this) { state = it; render() }
        ticker.post(tick)
    }

    override fun onPause() {
        Wearable.getDataClient(this).removeListener(this)
        ticker.removeCallbacks(tick)
        super.onPause()
    }

    override fun onDataChanged(events: DataEventBuffer) {
        for (e in events) {
            if (e.type != DataEvent.TYPE_CHANGED || e.dataItem.uri.path != WatchState.DATA_PATH) continue
            state = WatchState.from(DataMapItem.fromDataItem(e.dataItem).dataMap)
        }
        WatchState.save(this, state)
        render()
    }

    private fun onButton() {
        if (!state.active) return
        WatchState.sendToPhone(this, if (state.paused) WatchState.RESUME_PATH else WatchState.PAUSE_PATH)
        button.text = if (state.paused) "Hervatten…" else "Pauze…"
    }

    private fun render() {
        val s = state
        if (!s.active) {
            where.text = "SkiTracker"
            speed.text = "–"
            unit.text = "km/u"
            topSpeed.text = ""
            distance.text = "Geen opname"
            totals.text = "Start de opname op je telefoon."
            button.visibility = View.GONE
            return
        }
        where.text = when {
            s.paused -> "Gepauzeerd"
            s.stale() -> "Telefoon niet bereikbaar"
            else -> s.where
        }
        speed.text = s.speed
        speed.setTextColor(if (s.speed.toIntOrNull() == null) SOFT else Color.WHITE)
        unit.text = "km/u"
        topSpeed.text = "TOP ${s.topKmh() ?: "–"} km/u"
        distance.text = "${s.distance} · ${clock(s.elapsedNow())}"
        totals.text = "${s.runs} runs · ${s.down} omlaag"
        button.visibility = View.VISIBLE
        button.text = if (s.paused) "Hervatten" else "Pauze"
    }

    private fun clock(ms: Long): String {
        val t = ms / 1000
        return "${t / 3600}:${((t / 60) % 60).toString().padStart(2, '0')}:${(t % 60).toString().padStart(2, '0')}"
    }

    private fun text(sp: Float, color: Int, bold: Boolean = false) = TextView(this).apply {
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
        setTextColor(color)
        gravity = Gravity.CENTER
        if (bold) typeface = Typeface.DEFAULT_BOLD
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    companion object {
        const val SOFT = 0xFFA0AEC0.toInt()
        const val ACCENT = 0xFF38BDF8.toInt()
        const val TOP = 0xFFFBBF24.toInt()
    }
}
