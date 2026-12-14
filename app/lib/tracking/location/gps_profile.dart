/// GPS settings per situation (docs/BATTERIJ.md).
enum GpsProfile {
  /// Skiing down: every second, high accuracy.
  run,

  /// On a lift: every few seconds, GPS.
  lift,

  /// Slow or waiting: every 10 s, GPS.
  slow,

  /// Standing still for a while: a GPS fix every 30 s until you move again
  /// (seen by the GPS or the accelerometer). Not fully off: Android keeps the
  /// foreground service (and the app) alive only while a location request is
  /// active.
  still,
}

enum BatteryMode { zuinig, normaal, precies }

extension BatteryModeLabel on BatteryMode {
  String get label => switch (this) {
        BatteryMode.zuinig => 'Zuinig',
        BatteryMode.normaal => 'Normaal',
        BatteryMode.precies => 'Precies',
      };

  String get description => switch (this) {
        BatteryMode.zuinig => 'Oude telefoon, lange dag of kou',
        BatteryMode.normaal => 'Voor iedereen',
        BatteryMode.precies => 'Korte dag of powerbank mee',
      };
}

enum GpsAccuracy { high, balanced, low }

class GpsRequest {
  const GpsRequest(this.interval, this.accuracy, this.distanceFilterM);

  final Duration interval;
  final GpsAccuracy accuracy;
  final int distanceFilterM;

  @override
  bool operator ==(Object other) =>
      other is GpsRequest &&
      other.interval == interval &&
      other.accuracy == accuracy &&
      other.distanceFilterM == distanceFilterM;

  @override
  int get hashCode => Object.hash(interval, accuracy, distanceFilterM);

  @override
  String toString() => 'GpsRequest(${interval.inSeconds}s, $accuracy, ${distanceFilterM}m)';
}

/// The table from docs/BATTERIJ.md.
GpsRequest gpsRequestFor(GpsProfile profile, BatteryMode mode) {
  switch (profile) {
    case GpsProfile.run:
      return GpsRequest(
          Duration(seconds: mode == BatteryMode.zuinig ? 2 : 1), GpsAccuracy.high, 0);
    case GpsProfile.lift:
      final s = switch (mode) {
        BatteryMode.zuinig => 10,
        BatteryMode.normaal => 5,
        BatteryMode.precies => 2,
      };
      // Real GPS, only less often. Balanced is mostly network location on the
      // mountain: coarse, sometimes old fixes, so the end of the ride and the
      // start of the run were seen late (or not at all).
      return GpsRequest(Duration(seconds: s), GpsAccuracy.high, 10);
    case GpsProfile.slow:
      return const GpsRequest(Duration(seconds: 10), GpsAccuracy.high, 10);
    case GpsProfile.still:
      // GPS once every 30 s. Network location (the old setting) is hundreds of
      // metres off on the mountain and the accelerometer often sleeps with the
      // screen off: after lunch the app could stay "still" for the rest of the
      // day. No distance filter: a fix keeps coming, also standing still.
      return const GpsRequest(Duration(seconds: 30), GpsAccuracy.high, 0);
  }
}
