import '../analysis/track_point.dart';
import 'gps_profile.dart';

/// Where fixes come from: the real GPS, or a GPX file played back (replay).
/// Platform code stays behind this interface (CLAUDE.md: Android first, iOS possible).
abstract interface class LocationSource {
  /// Starts delivering fixes with the given request.
  Stream<TrackPoint> start(GpsRequest request);

  /// Changes interval/accuracy while running.
  Future<void> update(GpsRequest request);

  Future<void> stop();

  /// For the notification and the screen: "neemt op" vs. "speelt af".
  bool get isReplay;
}

/// Result of asking for permissions before a real recording.
enum LocationPermissionResult { granted, denied, deniedForever, serviceOff }
