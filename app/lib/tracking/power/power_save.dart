import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The phone's battery saver. On many Android phones (Samsung among them) it
/// stops the GPS while the screen is off, and there is no per-app exception.
/// Platform code stays behind this interface (CLAUDE.md: Android first).
abstract interface class PowerSave {
  /// True when battery saver is on. False when unknown.
  Future<bool> isOn();

  /// Opens the battery saver settings screen.
  Future<void> openSettings();
}

/// Android: PowerChannel.kt via a method channel.
class AndroidPowerSave implements PowerSave {
  static const _channel = MethodChannel('nl.skitracker/power');

  @override
  Future<bool> isOn() async {
    try {
      return await _channel.invokeMethod<bool>('isPowerSaveMode') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      await _channel.invokeMethod<void>('openSettings');
    } on PlatformException {
      // Nothing to open: the dialog already told the user what to do.
    } on MissingPluginException {
      // Same.
    }
  }
}

/// Web, and iOS for now (Low Power Mode does not stop location updates).
class NoPowerSave implements PowerSave {
  @override
  Future<bool> isOn() async => false;

  @override
  Future<void> openSettings() async {}
}

PowerSave platformPowerSave() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? AndroidPowerSave() : NoPowerSave();
