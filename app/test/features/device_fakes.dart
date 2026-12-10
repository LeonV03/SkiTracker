import 'package:skitracker/tracking/device/device.dart';

class FakeDevice implements Device {
  FakeDevice({this.powerSave = false, this.battery, this.version});

  bool powerSave;
  int? battery;
  String? version;
  int opened = 0;

  @override
  Future<bool> isPowerSaveOn() async => powerSave;

  @override
  Future<void> openPowerSaveSettings() async => opened++;

  @override
  Future<int?> batteryPercent() async => battery;

  @override
  Future<String?> appVersion() async => version;
}
