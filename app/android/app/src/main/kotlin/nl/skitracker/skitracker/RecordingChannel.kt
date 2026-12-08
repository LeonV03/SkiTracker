package nl.skitracker.skitracker

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The link between Dart (lib/tracking/notification/) and the recording notification.
 *
 * Dart -> Android: "show" (content of the notification) and "hide".
 * Android -> Dart: "pause" and "resume" when a notification button is tapped.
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
                    result.success(null)
                }
                "hide" -> {
                    RecordingService.hide(context)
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
