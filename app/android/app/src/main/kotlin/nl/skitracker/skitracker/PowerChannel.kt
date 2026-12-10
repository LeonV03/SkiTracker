package nl.skitracker.skitracker

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Battery saver (lib/tracking/power/power_save.dart).
 *
 * Android has no per-app exception for battery saver, and on many phones it
 * turns the GPS off while the screen is off. So the app warns before a
 * recording starts and offers a shortcut to the setting.
 *
 * "isPowerSaveMode" -> Boolean, "openSettings" -> opens the battery saver screen.
 */
object PowerChannel {
    private const val NAME = "nl.skitracker/power"

    fun attach(context: Context, engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, NAME).setMethodCallHandler { call, result ->
            when (call.method) {
                "isPowerSaveMode" -> {
                    val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                    result.success(pm.isPowerSaveMode)
                }
                "openSettings" -> {
                    open(context, Settings.ACTION_BATTERY_SAVER_SETTINGS) || open(context, Settings.ACTION_SETTINGS)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun open(context: Context, action: String): Boolean = try {
        context.startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (e: ActivityNotFoundException) {
        false
    }
}
