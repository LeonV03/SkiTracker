import 'dart:math' as math;

import '../analysis/area_geo.dart';
import '../analysis/geo.dart';
import '../analysis/track_point.dart';
import 'gps_profile.dart';

/// Picks the GPS profile from the last fixes (docs/BATTERIJ.md):
/// faster than 8 km/h downhill → run; moving up along a lift line → lift;
/// under 5 km/h → slow; still for 2 minutes → still.
class ProfileSelector {
  ProfileSelector(this.geo, {this.window = const Duration(seconds: 20)});

  final AreaGeo? geo;
  final Duration window;

  final List<TrackPoint> _recent = [];
  GpsProfile _profile = GpsProfile.run;
  DateTime? _slowSince;
  DateTime? _lastFast;

  GpsProfile get profile => _profile;

  /// Last speed estimate in m/s (also shown on screen).
  double speedMs = 0;

  GpsProfile add(TrackPoint p) {
    _recent.add(p);
    // Keep the window, but never fewer than 2 fixes (sparse in lift/slow mode).
    while (_recent.length > 2 && p.time.difference(_recent.first.time) > window) {
      _recent.removeAt(0);
    }
    speedMs = _speedOver(const Duration(seconds: 5));
    // Over the whole window GPS jitter averages out: tells standing from walking.
    final windowSpeed = _speedOver(window);
    final now = p.time;
    final fast = speedMs > 8 / 3.6 && windowSpeed > 1;
    if (fast) _lastFast = now;

    // In `still` the fixes come from network location about once a minute and
    // carry no speed. When one lies clearly away from the one before, you are
    // moving again, also if the accelerometer missed it (screen off, in a car).
    if (_profile == GpsProfile.still && _movedSinceLastFix()) {
      _profile = GpsProfile.slow;
      _slowSince = null;
    }

    if (_onLift()) {
      _profile = GpsProfile.lift;
      _slowSince = null;
    } else if (fast) {
      _profile = GpsProfile.run;
      _slowSince = null;
    } else if (speedMs < 5 / 3.6 || windowSpeed < 0.7) {
      _slowSince ??= now;
      final slowFor = now.difference(_slowSince!);
      if (windowSpeed < 0.7 && slowFor >= const Duration(minutes: 2)) {
        _profile = GpsProfile.still;
      } else {
        // Short slow moments in a run (a turn, a flat bit) keep the 1 s rate.
        // Only in a run: a fast lift counts as "fast" too, and standing at
        // the top station is not a moment in a run.
        final inRun = _profile == GpsProfile.run &&
            _lastFast != null &&
            now.difference(_lastFast!) <= const Duration(seconds: 15);
        if (!inRun && _profile != GpsProfile.still) _profile = GpsProfile.slow;
      }
    }
    return _profile;
  }

  /// The accelerometer saw movement: leave `still` straight away.
  GpsProfile wake() {
    if (_profile == GpsProfile.still) {
      _profile = GpsProfile.slow;
      _slowSince = null;
    }
    return _profile;
  }

  /// Speed over (about) the last [span]: device speed if reported, else
  /// displacement between the first fix in that span and the last one.
  double _speedOver(Duration span) {
    if (_recent.length < 2) return _recent.lastOrNull?.speed ?? 0;
    final last = _recent.last;
    var first = _recent.first;
    for (final p in _recent.reversed.skip(1)) {
      first = p;
      if (last.time.difference(p.time) >= span) break;
    }
    final dt = last.time.difference(first.time).inMilliseconds / 1000;
    var moved = 0.0;
    if (dt > 0) {
      final d = haversineM(first.lon, first.lat, last.lon, last.lat);
      // A jump within the accuracy of the fixes is noise, not speed.
      if (d > math.max(first.accuracy ?? 0, last.accuracy ?? 0)) moved = d / dt;
    }
    // A speed of exactly 0 usually means "not measured" (network location,
    // browsers): then the displacement tells more. Some phones also report a
    // speed far too low (1 km/h at 60): then too, trust the displacement.
    final device = last.speed;
    if (device != null && device > 0 && span <= const Duration(seconds: 5)) {
      final clearlyMoving = moved > 3 && dt >= 2;
      return clearlyMoving && device < moved * 0.5 ? moved : device;
    }
    return moved;
  }

  /// The last fix is further from the one before than either could be off,
  /// at walking pace or more.
  bool _movedSinceLastFix() {
    if (_recent.length < 2) return false;
    final a = _recent[_recent.length - 2], b = _recent.last;
    final dt = b.time.difference(a.time).inMilliseconds / 1000;
    if (dt <= 0) return false;
    final d = haversineM(a.lon, a.lat, b.lon, b.lat);
    final noise = math.max(30.0, math.max(a.accuracy ?? 0, b.accuracy ?? 0));
    return d > noise && d / dt >= 0.7;
  }

  /// Close to a lift line and moving towards its top station.
  bool _onLift() {
    final g = geo;
    if (g == null || _recent.length < 2) return false;
    final a = _recent.first, b = _recent.last, prev = _recent[_recent.length - 2];
    if (b.time.difference(a.time) < const Duration(seconds: 8)) return false;
    for (final lift in g.lifts) {
      if (!lift.line.near(b.lon, b.lat, 30)) continue;
      final pb = lift.line.project(b.lon, b.lat);
      if (pb.distanceM > 30) continue;
      final pa = lift.line.project(a.lon, a.lat);
      if (pa.distanceM > 30) continue;
      // The last step must still go up the line: off at the top station (or
      // skiing down under it) ends the ride now, not when the lift fixes have
      // left the window.
      final pPrev = lift.line.project(prev.lon, prev.lat);
      if (pb.alongM - pPrev.alongM < 1) continue;
      final progressM = pb.alongM - pa.alongM;
      final dt = b.time.difference(a.time).inMilliseconds / 1000;
      final v = progressM / dt;
      final altOk = (a.alt == null || b.alt == null) || (b.alt! - a.alt! > -5);
      if (v > 0.5 && v < 12 && altOk && progressM > math.min(30, lift.line.lengthM * 0.1)) {
        return true;
      }
    }
    return false;
  }
}
