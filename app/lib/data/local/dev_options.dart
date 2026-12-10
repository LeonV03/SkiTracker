import 'package:flutter/foundation.dart';

import '../../tracking/device/device.dart';
import 'settings_store.dart';

/// Hidden options for the maker of the app. Tap the version number at the
/// bottom of Gebieden 7 times to turn the "Testrit" button on or off. Friends
/// do not see it, so they cannot put test rides in the group by accident.
class DevOptions extends ChangeNotifier {
  DevOptions({required this.settings, required this.device});

  final SettingsStore settings;
  final Device device;

  static const _testRideKey = 'dev_test_ride';
  static const tapsNeeded = 7;

  bool testRide = false;

  /// The installed version, e.g. "1.2.5"; null when unknown (web, debug).
  String? version;

  Future<void> load() async {
    testRide = await settings.readCache(_testRideKey) == 'true';
    version = await device.appVersion();
    notifyListeners();
  }

  /// Turns the Testrit button on or off. Returns the new value.
  Future<bool> toggleTestRide() async {
    testRide = !testRide;
    await settings.writeCache(_testRideKey, '$testRide');
    notifyListeners();
    return testRide;
  }
}
