package nl.skitracker.skitracker.wear

import androidx.wear.tiles.TileService
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.WearableListenerService

/** Receives the recording from the phone, stores it and refreshes the tile. */
class PhoneDataService : WearableListenerService() {
    override fun onDataChanged(events: DataEventBuffer) {
        var latest: WatchState? = null
        for (e in events) {
            if (e.type != DataEvent.TYPE_CHANGED || e.dataItem.uri.path != WatchState.DATA_PATH) continue
            latest = WatchState.from(DataMapItem.fromDataItem(e.dataItem).dataMap)
        }
        val s = latest ?: return
        WatchState.save(this, s)
        TileService.getUpdater(this).requestUpdate(RecordingTileService::class.java)
    }
}
