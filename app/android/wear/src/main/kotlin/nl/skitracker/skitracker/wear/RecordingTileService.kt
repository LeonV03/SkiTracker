package nl.skitracker.skitracker.wear

import androidx.wear.protolayout.ActionBuilders
import androidx.wear.protolayout.ColorBuilders.argb
import androidx.wear.protolayout.DimensionBuilders
import androidx.wear.protolayout.DimensionBuilders.dp
import androidx.wear.protolayout.DimensionBuilders.sp
import androidx.wear.protolayout.LayoutElementBuilders
import androidx.wear.protolayout.ModifiersBuilders
import androidx.wear.protolayout.ResourceBuilders
import androidx.wear.protolayout.TimelineBuilders
import androidx.wear.tiles.RequestBuilders
import androidx.wear.tiles.TileBuilders
import androidx.wear.tiles.TileService
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture

/**
 * The tile (swipe from the watch face): big current speed, the day's top
 * speed, km, time and runs, a ring showing speed against the top, and a
 * Pauze / Hervatten button. Tapping the rest opens the watch screen.
 *
 * Refreshed when the phone sends new data (PhoneDataService); Wear OS itself
 * limits how often a tile may redraw.
 */
class RecordingTileService : TileService() {
    override fun onTileRequest(requestParams: RequestBuilders.TileRequest): ListenableFuture<TileBuilders.Tile> {
        var s = WatchState.load(this)
        when (requestParams.currentState.lastClickableId) {
            PAUSE -> {
                WatchState.sendToPhone(this, WatchState.PAUSE_PATH)
                s = s.copy(paused = true, clockBaseMs = -1, elapsedMs = s.elapsedNow(), speed = "–")
            }
            RESUME -> {
                WatchState.sendToPhone(this, WatchState.RESUME_PATH)
                s = s.copy(paused = false)
            }
        }
        val tile = TileBuilders.Tile.Builder()
            .setResourcesVersion(RESOURCES)
            // While recording, also redraw every minute for the clock.
            .setFreshnessIntervalMillis(if (s.active && !s.paused) 60_000 else 0)
            .setTileTimeline(TimelineBuilders.Timeline.fromLayoutElement(layout(s)))
            .build()
        return Futures.immediateFuture(tile)
    }

    override fun onTileResourcesRequest(
        requestParams: RequestBuilders.ResourcesRequest,
    ): ListenableFuture<ResourceBuilders.Resources> =
        Futures.immediateFuture(ResourceBuilders.Resources.Builder().setVersion(RESOURCES).build())

    private fun layout(s: WatchState): LayoutElementBuilders.LayoutElement {
        val open = ModifiersBuilders.Modifiers.Builder()
            .setClickable(
                ModifiersBuilders.Clickable.Builder()
                    .setId(OPEN)
                    .setOnClick(
                        ActionBuilders.LaunchAction.Builder()
                            .setAndroidActivity(
                                ActionBuilders.AndroidActivity.Builder()
                                    .setPackageName(packageName)
                                    .setClassName(WatchActivity::class.java.name)
                                    .build(),
                            )
                            .build(),
                    )
                    .build(),
            )
            .build()

        val col = LayoutElementBuilders.Column.Builder()
            .setHorizontalAlignment(LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER)
            .setModifiers(open)

        if (!s.active) {
            col.addContent(text("SkiTracker", 14f, SOFT))
            col.addContent(text("Geen opname", 18f, WHITE, bold = true))
            col.addContent(text("Start op je telefoon", 13f, SOFT))
            return box(col.build())
        }

        val top = when {
            s.paused -> "Gepauzeerd"
            s.stale() -> "Telefoon niet bereikbaar"
            else -> s.where
        }
        val speedKmh = s.speed.toIntOrNull()
        val topKmh = s.topKmh()
        col.addContent(text(top, 12f, SOFT))
        // Current speed: the biggest thing on the tile.
        col.addContent(text(s.speed, 54f, if (speedKmh == null) SOFT else WHITE, bold = true))
        col.addContent(text("km/u", 11f, SOFT))
        col.addContent(spacer(2f))
        // Top speed of the day: second most important, in its own colour.
        col.addContent(
            LayoutElementBuilders.Row.Builder()
                .setVerticalAlignment(LayoutElementBuilders.VERTICAL_ALIGN_BOTTOM)
                .addContent(text("TOP ", 12f, TOP, bold = true))
                .addContent(text(topKmh?.toString() ?: "–", 22f, TOP, bold = true))
                .addContent(text(" km/u", 12f, TOP))
                .build(),
        )
        col.addContent(spacer(2f))
        col.addContent(text("${s.distance} · ${WatchState.hoursMinutes(s.elapsedNow())} · ${s.runs} runs", 12f, SOFT))
        col.addContent(spacer(6f))
        col.addContent(button(if (s.paused) "Hervatten" else "Pauze", if (s.paused) RESUME else PAUSE))

        // Ring along the edge: how close the current speed is to the top speed
        // (full ring = your top). Open at the bottom, where the button is.
        val scale = maxOf(topKmh ?: 0, speedKmh ?: 0, MIN_SCALE_KMH).toFloat()
        val fraction = ((speedKmh ?: 0) / scale).coerceIn(0f, 1f)
        return LayoutElementBuilders.Box.Builder()
            .setWidth(DimensionBuilders.expand())
            .setHeight(DimensionBuilders.expand())
            .addContent(arc(-RING_DEGREES / 2, RING_DEGREES, TRACK))
            .apply { if (fraction > 0f) addContent(arc(-RING_DEGREES / 2, RING_DEGREES * fraction, SPEED)) }
            .addContent(box(col.build()))
            .build()
    }

    /** A line along the edge, starting at [from] degrees (0 = 12 o'clock, clockwise). */
    private fun arc(from: Float, length: Float, color: Int) =
        LayoutElementBuilders.Arc.Builder()
            .setAnchorAngle(DimensionBuilders.degrees(from))
            .setAnchorType(LayoutElementBuilders.ARC_ANCHOR_START)
            .addContent(
                LayoutElementBuilders.ArcLine.Builder()
                    .setLength(DimensionBuilders.degrees(length))
                    .setThickness(dp(7f))
                    .setColor(argb(color))
                    .build(),
            )
            .build()

    private fun box(content: LayoutElementBuilders.LayoutElement) =
        LayoutElementBuilders.Box.Builder()
            .setWidth(DimensionBuilders.expand())
            .setHeight(DimensionBuilders.expand())
            .setHorizontalAlignment(LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER)
            .setVerticalAlignment(LayoutElementBuilders.VERTICAL_ALIGN_CENTER)
            .addContent(content)
            .build()

    private fun text(value: String, size: Float, color: Int, bold: Boolean = false) =
        LayoutElementBuilders.Text.Builder()
            .setText(value)
            .setMaxLines(1)
            .setFontStyle(
                LayoutElementBuilders.FontStyle.Builder()
                    .setSize(sp(size))
                    .setColor(argb(color))
                    .setWeight(
                        if (bold) LayoutElementBuilders.FONT_WEIGHT_BOLD else LayoutElementBuilders.FONT_WEIGHT_NORMAL,
                    )
                    .build(),
            )
            .build()

    private fun spacer(height: Float) =
        LayoutElementBuilders.Spacer.Builder().setHeight(dp(height)).build()

    private fun button(label: String, id: String) =
        LayoutElementBuilders.Box.Builder()
            .setModifiers(
                ModifiersBuilders.Modifiers.Builder()
                    .setClickable(
                        ModifiersBuilders.Clickable.Builder()
                            .setId(id)
                            .setOnClick(ActionBuilders.LoadAction.Builder().build())
                            .build(),
                    )
                    .setBackground(
                        ModifiersBuilders.Background.Builder()
                            .setColor(argb(ACCENT))
                            .setCorner(ModifiersBuilders.Corner.Builder().setRadius(dp(18f)).build())
                            .build(),
                    )
                    .setPadding(
                        ModifiersBuilders.Padding.Builder()
                            .setStart(dp(16f)).setEnd(dp(16f)).setTop(dp(5f)).setBottom(dp(5f))
                            .build(),
                    )
                    .build(),
            )
            .addContent(text(label, 14f, BLACK, bold = true))
            .build()

    companion object {
        private const val RESOURCES = "2"
        private const val OPEN = "open"
        private const val PAUSE = "pause"
        private const val RESUME = "resume"
        private const val WHITE = 0xFFFFFFFF.toInt()
        private const val BLACK = 0xFF000000.toInt()
        private const val SOFT = 0xFFA0AEC0.toInt()
        private const val ACCENT = 0xFF38BDF8.toInt()
        private const val SPEED = 0xFF38BDF8.toInt()
        private const val TOP = 0xFFFBBF24.toInt()
        private const val TRACK = 0xFF1F2937.toInt()
        private const val RING_DEGREES = 260f
        /** Below this the ring is not stretched to a low top speed. */
        private const val MIN_SCALE_KMH = 30
    }
}
