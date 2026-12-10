package nl.skitracker.skitracker

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * Uses one Flutter engine for the whole process instead of one per screen.
 *
 * Swiping the app away then only closes the screen: the Dart code (and so the
 * recording) keeps running for as long as [RecordingService] keeps the process
 * in the foreground. Opening the app again shows the same, running app.
 */
class MainActivity : FlutterActivity() {
    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ENGINE_ID)?.let { return it }

        val app = context.applicationContext
        val engine = FlutterEngine(app)
        RecordingChannel.attach(app, engine)
        DeviceChannel.attach(app, engine)
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        cache.put(ENGINE_ID, engine)
        return engine
    }

    companion object {
        const val ENGINE_ID = "main"
    }
}
