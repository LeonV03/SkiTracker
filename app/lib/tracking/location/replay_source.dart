import 'dart:async';

import '../analysis/geo.dart';
import '../analysis/track_point.dart';
import 'gps_profile.dart';
import 'location_source.dart';

/// Plays a recorded track back as if it were the GPS (ENABLE_GPS_REPLAY).
///
/// Times are shifted so the track starts now; [speed] makes it run faster
/// (20x: a 4-hour day in 12 minutes). The current [GpsRequest] is honoured
/// like a real GPS would: fixes closer together than the interval are skipped,
/// and in the `still` profile nothing comes until the track moves again.
class ReplayLocationSource implements LocationSource {
  ReplayLocationSource(this.track, {this.speed = 1, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final List<TrackPoint> track;
  final double speed;
  final DateTime Function() _clock;

  StreamController<TrackPoint>? _out;
  Timer? _timer;
  GpsRequest _request = gpsRequestFor(GpsProfile.run, BatteryMode.normaal);
  int _index = 0;
  TrackPoint? _lastEmitted;
  late DateTime _shift;

  @override
  bool get isReplay => true;

  /// 0..1, for the screen.
  double get progress => track.isEmpty ? 1 : _index / track.length;

  bool get finished => _index >= track.length;

  @override
  Stream<TrackPoint> start(GpsRequest request) {
    _request = request;
    _out = StreamController<TrackPoint>(onCancel: stop);
    if (track.isEmpty) {
      _out!.close();
      return _out!.stream;
    }
    final now = _clock().toUtc();
    _shift = now;
    _schedule();
    return _out!.stream;
  }

  DateTime _shifted(TrackPoint p) => _shift.add(p.time.difference(track.first.time));

  void _schedule() {
    if (_index >= track.length) {
      _out?.close();
      return;
    }
    final wait = _index == 0
        ? Duration.zero
        : track[_index].time.difference(track[_index - 1].time) * (1 / speed);
    _timer = Timer(wait, () {
      final p = track[_index];
      _index++;
      if (_shouldEmit(p)) {
        _lastEmitted = p;
        _out?.add(TrackPoint(
          time: _shifted(p),
          lat: p.lat,
          lon: p.lon,
          gpsAlt: p.gpsAlt,
          baroAlt: p.baroAlt,
          speed: p.speed,
          accuracy: p.accuracy,
        ));
      }
      _schedule();
    });
  }

  bool _shouldEmit(TrackPoint p) {
    final last = _lastEmitted;
    if (last == null) return true;
    final dt = p.time.difference(last.time);
    final moved = haversineM(last.lon, last.lat, p.lon, p.lat);
    if (_request.accuracy == GpsAccuracy.low) {
      // "Still": like the accelerometer waking the GPS when you move away.
      return moved > 20 || dt >= _request.interval;
    }
    if (dt < _request.interval) return false;
    return moved >= _request.distanceFilterM;
  }

  @override
  Future<void> update(GpsRequest request) async => _request = request;

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    final out = _out;
    _out = null;
    if (out != null && !out.isClosed) await out.close();
  }
}
