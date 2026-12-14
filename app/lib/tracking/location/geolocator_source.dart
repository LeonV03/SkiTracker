import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../analysis/track_point.dart';
import 'gps_profile.dart';
import 'location_source.dart';

/// The real GPS via geolocator. On Android this uses the Fused Location
/// Provider. RecordingService.kt (a foreground service of type location, with
/// the live notification) keeps it going with the screen off or the app closed.
class GeolocatorLocationSource implements LocationSource {
  StreamController<TrackPoint>? _out;
  StreamSubscription<Position>? _sub;
  GpsRequest? _request;

  @override
  bool get isReplay => false;

  /// Asks for location permission (while in use is enough: the foreground
  /// service keeps receiving fixes with the screen off).
  static Future<LocationPermissionResult> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationPermissionResult.serviceOff;
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    return switch (p) {
      LocationPermission.always || LocationPermission.whileInUse => LocationPermissionResult.granted,
      LocationPermission.deniedForever => LocationPermissionResult.deniedForever,
      _ => LocationPermissionResult.denied,
    };
  }

  /// Location is on and allowed, without asking (for an automatic resume).
  static Future<bool> hasPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  }

  @override
  Stream<TrackPoint> start(GpsRequest request) {
    _out = StreamController<TrackPoint>(onCancel: stop);
    _listen(request);
    return _out!.stream;
  }

  void _listen(GpsRequest request) {
    _request = request;
    _sub?.cancel();
    _sub = Geolocator.getPositionStream(locationSettings: _settings(request)).listen(
      (pos) => _out?.add(TrackPoint(
        time: pos.timestamp.toUtc(),
        lat: pos.latitude,
        lon: pos.longitude,
        gpsAlt: pos.altitude == 0 ? null : pos.altitude,
        speed: pos.speed < 0 ? null : pos.speed,
        accuracy: pos.accuracy,
      )),
      onError: (Object e) => _out?.addError(e),
      // The platform stream ended by itself (provider reset, error): ask again,
      // or the recording would go on without fixes.
      onDone: () {
        final r = _request;
        if (_out == null || r == null) return;
        Future<void>.delayed(const Duration(seconds: 5), () {
          if (_out != null && _request == r) _listen(r);
        });
      },
    );
  }

  LocationSettings _settings(GpsRequest r) {
    final accuracy = switch (r.accuracy) {
      GpsAccuracy.high => LocationAccuracy.best,
      GpsAccuracy.balanced => LocationAccuracy.medium,
      // Network location (Fused LOW_POWER). Not `lowest`: that is PASSIVE and
      // asks for no fixes at all, so the GPS never noticed you moving again.
      GpsAccuracy.low => LocationAccuracy.low,
    };
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: accuracy,
        distanceFilter: r.distanceFilterM,
        intervalDuration: r.interval,
        // Height above sea level (like the map), not above the ellipsoid (~48 m off here).
        useMSLAltitude: true,
        // No foregroundNotificationConfig: RecordingService.kt is the foreground
        // service, with our own live notification (features/map/recording_notification.dart).
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: accuracy,
        distanceFilter: r.distanceFilterM,
        activityType: ActivityType.fitness,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }
    return LocationSettings(accuracy: accuracy, distanceFilter: r.distanceFilterM);
  }

  @override
  Future<void> update(GpsRequest request) async {
    // Changing interval/accuracy means a new request to the Fused provider.
    if (request == _request || _out == null) return;
    _listen(request);
  }

  @override
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    final out = _out;
    _out = null;
    if (out != null && !out.isClosed) await out.close();
  }
}
