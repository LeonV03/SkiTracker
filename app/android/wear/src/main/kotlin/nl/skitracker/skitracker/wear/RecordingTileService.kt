package nl.skitracker.skitracker.wear

import androidx.wear.protolayout.ActionBuilders
import androidx.wear.protolayout.ColorBuilders.argb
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
 * The tile (swipe from the watch face): speed, km, time and runs, with a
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
        col.addContent(text(top, 13f, SOFT))
        col.addContent(text(s.speed, 44f, WHITE, bold = true))
        col.addContent(text("km/u", 13f, SOFT))
        col.addContent(text("${s.distance} · ${WatchState.hoursMinutes(s.elapsedNow())}", 16f, WHITE, bold = true))
        col.addContent(text("${s.runs} runs · top ${s.top}", 13f, SOFT))
        col.addContent(spacer(6f))
        col.addContent(button(if (s.paused) "Hervatten" else "Pauze", if (s.paused) RESUME else PAUSE))
        return box(col.build())
    }

    private fun box(content: LayoutElementBuilders.LayoutElement) =
        LayoutElementBuilders.Box.Builder()
            .setWidth(androidx.wear.protolayout.DimensionBuilders.expand())
            .setHeight(androidx.wear.protolayout.DimensionBuilders.expand())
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
                            .setStart(dp(18f)).setEnd(dp(18f)).setTop(dp(6f)).setBottom(dp(6f))
                            .build(),
                    )
                    .build(),
            )
            .addContent(text(label, 15f, BLACK, bold = true))
            .build()

    companion object {
        private const val RESOURCES = "1"
        private const val OPEN = "open"
        private const val PAUSE = "pause"
        private const val RESUME = "resume"
        private const val WHITE = 0xFFFFFFFF.toInt()
        private const val BLACK = 0xFF000000.toInt()
        private const val SOFT = 0xFFA0AEC0.toInt()
        private const val ACCENT = 0xFF38BDF8.toInt()
    }
}
