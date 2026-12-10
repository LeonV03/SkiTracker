package nl.skitracker.skitracker

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Phone state for Dart (lib/tracking/device/device.dart).
 *
 * "isPowerSaveMode" -> Boolean. Android has no per-app exception for battery
 *   saver, and on many phones it turns the GPS off while the screen is off.
 * "openPowerSaveSettings" -> opens the battery saver screen.
 * "batteryPercent" -> Int (0-100) or null.
 * "appVersion" -> String, e.g. "1.2.5" (the release tag, set by the build).
 */
object DeviceChannel {
    private const val NAME = "nl.skitracker/device"

    fun attach(context: Context, engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, NAME).setMethodCallHandler { call, result ->
            when (call.method) {
                "isPowerSaveMode" -> result.success(isPowerSaveMode(context))
                "openPowerSaveSettings" -> {
                    openPowerSaveSettings(context)
                    result.success(null)
                }
                "batteryPercent" -> {
                    val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                    val p = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                    result.success(if (p in 0..100) p else null)
                }
                "appVersion" -> result.success(appVersion(context))
                else -> result.notImplemented()
            }
        }
    }

    fun isPowerSaveMode(context: Context): Boolean =
        (context.getSystemService(Context.POWER_SERVICE) as PowerManager).isPowerSaveMode

    fun openPowerSaveSettings(context: Context) {
        open(context, Settings.ACTION_BATTERY_SAVER_SETTINGS) || open(context, Settings.ACTION_SETTINGS)
    }

    private fun appVersion(context: Context): String? = try {
        val pm = context.packageManager
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageInfo(context.packageName, android.content.pm.PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageInfo(context.packageName, 0)
        }
        info.versionName
    } catch (e: Exception) {
        null
    }

    private fun open(context: Context, action: String): Boolean = try {
        context.startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (e: ActivityNotFoundException) {
        false
    }
}
