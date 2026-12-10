package nl.skitracker.skitracker

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The link between Dart (lib/tracking/notification/) and the recording notification.
 *
 * Dart -> Android: "show" (content of the notification), "hide", and
 * "askStillSkiing" / "clearAsk" (Alerts).
 * Android -> Dart: "pause" and "resume" when a button in the notification or
 * on the watch is tapped; "keepGoing" and "stop" from "Ski je nog?".
 * "show" and "hide" also go to the watch (WatchLink).
 */
object RecordingChannel {
    private const val NAME = "nl.skitracker/recording"
    private var channel: MethodChannel? = null

    fun attach(context: Context, engine: FlutterEngine) {
        val ch = MethodChannel(engine.dartExecutor.binaryMessenger, NAME)
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "show" -> {
                    RecordingService.show(context, RecordingContent.from(call.arguments))
                    WatchLink.send(context, call.arguments)
                    result.success(null)
                }
                "hide" -> {
                    RecordingService.hide(context)
                    WatchLink.clear(context)
                    result.success(null)
                }
                "askStillSkiing" -> {
                    Alerts.askStillSkiing(context)
                    result.success(null)
                }
                "clearAsk" -> {
                    Alerts.cancel(context, Alerts.STILL_SKIING)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        channel = ch
    }

    /** Must run on the main thread (a BroadcastReceiver does). */
    fun send(method: String) {
        channel?.invokeMethod(method, null)
    }
}
