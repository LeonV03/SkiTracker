import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Phone state: battery saver, battery level and the app version.
/// Platform code stays behind this interface (CLAUDE.md: Android first).
abstract interface class Device {
  /// True when battery saver is on. On many Android phones (Samsung among
  /// them) it stops the GPS while the screen is off, and there is no per-app
  /// exception. False when unknown.
  Future<bool> isPowerSaveOn();

  /// Opens the battery saver settings screen.
  Future<void> openPowerSaveSettings();

  /// Battery level 0-100, or null when unknown.
  Future<int?> batteryPercent();

  /// The installed version, e.g. "1.2.5", or null when unknown.
  Future<String?> appVersion();
}

/// Android: DeviceChannel.kt via a method channel.
class AndroidDevice implements Device {
  static const _channel = MethodChannel('nl.skitracker/device');

  Future<T?> _call<T>(String method) async {
    try {
      return await _channel.invokeMethod<T>(method);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> isPowerSaveOn() async => await _call<bool>('isPowerSaveMode') ?? false;

  @override
  Future<void> openPowerSaveSettings() => _call<void>('openPowerSaveSettings');

  @override
  Future<int?> batteryPercent() => _call<int>('batteryPercent');

  @override
  Future<String?> appVersion() => _call<String>('appVersion');
}

/// Web, and iOS for now (Low Power Mode does not stop location updates).
class NoDevice implements Device {
  const NoDevice();

  @override
  Future<bool> isPowerSaveOn() async => false;

  @override
  Future<void> openPowerSaveSettings() async {}

  @override
  Future<int?> batteryPercent() async => null;

  @override
  Future<String?> appVersion() async => null;
}

Device platformDevice() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? AndroidDevice() : const NoDevice();
