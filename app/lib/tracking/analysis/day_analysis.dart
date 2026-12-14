import 'dart:math' as math;

import 'area_geo.dart';
import 'geo.dart';
import 'track_point.dart';

/// Thresholds from docs/ARCHITECTUUR.md. Starting values; tune with real data.
class AnalysisSettings {
  const AnalysisSettings({
    this.maxAccuracyM = 25,
    this.maxSpeedMs = 33, // ~120 km/h: faster is a GPS error, not a skier
    this.liftMaxDistanceM = 30,
    this.liftMinProgress = 0.6,
    this.liftMinDuration = const Duration(seconds: 45),
    this.liftMaxDropM = 10,
    this.liftMinLengthM = 100,
    this.stillSpeedMs = 0.7,
    this.pauseMin = const Duration(minutes: 2),
    this.hutRadiusM = 40,
    this.hutMin = const Duration(minutes: 10),
    this.queueRadiusM = 100,
    this.runMinDropM = 30,
    this.runMinDistanceM = 200,
    this.topSpeedWindow = const Duration(seconds: 2), // held for 2 s (was 3 s until 2026-12-14)
    this.topSpeedMaxAccuracyM = 10,
    this.pisteMaxDistanceM = 35,
  });

  /// A test ride (walking, cycling, by car): every moving stretch of 200 m or
  /// more counts as a "run", also on the flat or uphill, up to ~250 km/h.
  const AnalysisSettings.testRide()
      : this(maxSpeedMs: 70, runMinDropM: double.negativeInfinity);

  final double maxAccuracyM;
  final double maxSpeedMs;
  final double liftMaxDistanceM;
  final double liftMinProgress;
  final Duration liftMinDuration;
  final double liftMaxDropM;
  final double liftMinLengthM;
  final double stillSpeedMs;
  final Duration pauseMin;
  final double hutRadiusM;
  final Duration hutMin;
  final double queueRadiusM;
  final double runMinDropM;
  final double runMinDistanceM;
  final Duration topSpeedWindow;
  final double topSpeedMaxAccuracyM;
  final double pisteMaxDistanceM;
}

enum SegmentType { lift, run, queue, pause, hut }

class Segment {
  Segment({
    required this.type,
    required this.start,
    required this.end,
    this.name,
    this.pistes = const [],
    this.pisteClass,
    this.distanceM = 0,
    this.verticalM = 0,
    this.topSpeedKmh = 0,
    this.firstIndex = 0,
    this.lastIndex = 0,
  });

  final SegmentType type;
  final DateTime start;
  final DateTime end;

  /// Lift name, hut name, or for a queue the lift it is for.
  final String? name;

  /// Runs: piste names in order.
  final List<String> pistes;

  /// Runs: class of the main piste (blue, red, black, skiroute).
  final String? pisteClass;
  final double distanceM;

  /// Runs: metres down. Lifts: metres up.
  final double verticalM;
  final double topSpeedKmh;

  /// Range in [DayAnalysis.points].
  final int firstIndex;
  final int lastIndex;

  Duration get duration => end.difference(start);

  double get avgSpeedKmh =>
      duration.inSeconds == 0 ? 0 : distanceM / duration.inSeconds * 3.6;
}

class DayStats {
  const DayStats({
    required this.runs,
    required this.liftRides,
    required this.hutVisits,
    required this.pauses,
    required this.topSpeedKmh,
    required this.skiDistanceM,
    required this.verticalDownM,
    required this.verticalUpM,
    required this.skiTime,
    required this.liftTime,
  });

  final int runs;
  final int liftRides;
  final int hutVisits;
  final int pauses;
  final double topSpeedKmh;
  final double skiDistanceM;
  final double verticalDownM;
  final double verticalUpM;
  final Duration skiTime;
  final Duration liftTime;

  static const empty = DayStats(
      runs: 0,
      liftRides: 0,
      hutVisits: 0,
      pauses: 0,
      topSpeedKmh: 0,
      skiDistanceM: 0,
      verticalDownM: 0,
      verticalUpM: 0,
      skiTime: Duration.zero,
      liftTime: Duration.zero);
}

class DayAnalysis {
  DayAnalysis({required this.points, required this.segments, required this.altitude});

  /// Cleaned points (outliers removed).
  final List<TrackPoint> points;

  /// Smoothed altitude per point in [points] (null if unknown).
  final List<double?> altitude;
  final List<Segment> segments;

  Iterable<Segment> get runs => segments.where((s) => s.type == SegmentType.run);
  Iterable<Segment> get lifts => segments.where((s) => s.type == SegmentType.lift);

  DayStats get stats {
    final runs = this.runs.toList();
    final lifts = this.lifts.toList();
    return DayStats(
      runs: runs.length,
      liftRides: lifts.length,
      hutVisits: segments.where((s) => s.type == SegmentType.hut).length,
      pauses: segments.where((s) => s.type == SegmentType.pause).length,
      topSpeedKmh: runs.fold(0.0, (m, r) => math.max(m, r.topSpeedKmh)),
      skiDistanceM: runs.fold(0.0, (s, r) => s + r.distanceM),
      verticalDownM: runs.fold(0.0, (s, r) => s + r.verticalM),
      verticalUpM: lifts.fold(0.0, (s, l) => s + l.verticalM),
      skiTime: runs.fold(Duration.zero, (s, r) => s + r.duration),
      liftTime: lifts.fold(Duration.zero, (s, l) => s + l.duration),
    );
  }
}

/// Turns a day of points into lifts, runs, queues, pauses and hut visits.
class DayAnalyzer {
  DayAnalyzer(this.geo, {this.settings = const AnalysisSettings()});

  final AreaGeo geo;
  final AnalysisSettings settings;

  /// Per point of the current analysis: is the skier standing still?
  List<bool> _still = const [];

  DayAnalysis analyze(List<TrackPoint> raw) {
    final pts = clean(raw);
    if (pts.length < 3) return DayAnalysis(points: pts, segments: const [], altitude: const []);
    final alt = smoothAltitude(pts);
    final speed = _speeds(pts);

    final lifts = _liftRides(pts, alt);
    final still = _stillSpans(pts, speed, lifts);
    final segments = <Segment>[...lifts];

    for (final span in still) {
      final (a, b) = span;
      final duration = pts[b].time.difference(pts[a].time);
      final c = _centroid(pts, a, b);
      final nextLift = lifts.where((l) => l.firstIndex >= b).firstOrNull;
      final liftIndex = nextLift == null ? -1 : lifts.indexOf(nextLift);
      final isQueue = nextLift != null &&
          nextLift.start.difference(pts[b].time) <= const Duration(seconds: 30) &&
          _distToLiftBottom(nextLift, c) <= settings.queueRadiusM;
      if (isQueue) {
        segments.add(Segment(
            type: SegmentType.queue,
            start: pts[a].time,
            end: nextLift.start,
            name: lifts[liftIndex].name,
            firstIndex: a,
            lastIndex: nextLift.firstIndex));
      } else if (duration >= settings.pauseMin) {
        // A short stop next to a hut (at a top station, say) is a pause, not a visit.
        final hut = duration >= settings.hutMin
            ? geo.nearestHut(c.lon, c.lat, maxM: settings.hutRadiusM)
            : null;
        segments.add(Segment(
            type: hut != null ? SegmentType.hut : SegmentType.pause,
            start: pts[a].time,
            end: pts[b].time,
            name: hut?.name,
            firstIndex: a,
            lastIndex: b));
      }
    }
    segments.sort((x, y) => x.firstIndex.compareTo(y.firstIndex));

    // Whatever lies between those segments is moving: a run if it goes down
    // enough. Never across a break in the recording (stopped, then started
    // again somewhere else): that is not skiing.
    final breaks = _breaks(pts);
    final result = <Segment>[];
    void piece(int a, int b) {
      // A long way up inside a moving stretch is a lift the map does not know
      // (or walking up): not skiing. Only the parts around it can be runs.
      var from = a;
      if (settings.runMinDropM > 0) {
        for (final (c0, c1) in _climbs(alt, a, b)) {
          if (c0 > from) {
            final run = _maybeRun(pts, alt, speed, from, c0);
            if (run != null) result.add(run);
          }
          from = math.max(from, c1);
        }
      }
      if (from < b) {
        final run = _maybeRun(pts, alt, speed, from, b);
        if (run != null) result.add(run);
      }
    }

    void runs(int a, int b) {
      var from = a;
      for (final i in breaks) {
        if (i <= from || i > b) continue;
        piece(from, i - 1);
        from = i;
      }
      piece(from, b);
    }

    var cursor = 0;
    for (final s in segments) {
      if (s.firstIndex > cursor) runs(cursor, s.firstIndex);
      result.add(s);
      cursor = math.max(cursor, s.lastIndex);
    }
    if (cursor < pts.length - 1) runs(cursor, pts.length - 1);
    return DayAnalysis(points: pts, segments: result, altitude: alt);
  }

  /// Climbs of at least [climbMinM] in [a]..[b]: (lowest index, highest index).
  static const climbMinM = 40.0;

  List<(int, int)> _climbs(List<double?> alt, int a, int b) {
    final out = <(int, int)>[];
    int? low, high;
    var climbing = false;
    for (var i = a; i <= b; i++) {
      final v = alt[i];
      if (v == null) continue;
      if (!climbing) {
        if (low == null || v < alt[low]!) low = i;
        if (v - alt[low]! >= climbMinM) {
          climbing = true;
          high = i;
        }
      } else {
        if (v > alt[high!]!) high = i;
        if (alt[high]! - v >= 10) {
          out.add((low!, high));
          climbing = false;
          low = i;
          high = null;
        }
      }
    }
    if (climbing) out.add((low!, high!));
    return out;
  }

  /// Indexes i where the recording had a break before point i: no fixes for
  /// over 5 minutes while you went more than 200 m (GPS off, not standing still).
  List<int> _breaks(List<TrackPoint> pts) => [
        for (var i = 1; i < pts.length; i++)
          if (pts[i].time.difference(pts[i - 1].time) > const Duration(minutes: 5) &&
              haversineM(pts[i - 1].lon, pts[i - 1].lat, pts[i].lon, pts[i].lat) > 200)
            i,
      ];

  // -- cleaning ------------------------------------------------------------------------

  /// Drops inaccurate fixes and points that imply an impossible speed.
  List<TrackPoint> clean(List<TrackPoint> raw) {
    final sorted = [...raw]..sort((a, b) => a.time.compareTo(b.time));
    final kept = <TrackPoint>[];
    for (final p in sorted) {
      if ((p.accuracy ?? 0) > settings.maxAccuracyM) continue;
      if (kept.isNotEmpty) {
        final last = kept.last;
        final dt = p.time.difference(last.time).inMilliseconds / 1000;
        if (dt <= 0) continue;
        final d = haversineM(last.lon, last.lat, p.lon, p.lat);
        if (d / dt > settings.maxSpeedMs) continue;
      }
      kept.add(p);
    }
    return kept;
  }

  /// True when the barometer altitudes are usable for this track: present on
  /// most fixes and moving along with the GPS (a stuck sensor stays flat).
  bool useBarometer(List<TrackPoint> pts) {
    final baro = pts.map((p) => p.baroAlt).whereType<double>().toList();
    if (baro.length < pts.length * 0.8) return false;
    final gps = pts.map((p) => p.gpsAlt).whereType<double>().toList();
    if (gps.length < 10) return true;
    double range(List<double> v) => v.reduce(math.max) - v.reduce(math.min);
    final gpsRange = range(gps);
    return gpsRange < 50 || range(baro) >= 0.3 * gpsRange;
  }

  /// Centered moving average over ±10 s. Barometer altitude when usable.
  List<double?> smoothAltitude(List<TrackPoint> pts, {Duration half = const Duration(seconds: 10)}) {
    final out = List<double?>.filled(pts.length, null);
    final baro = useBarometer(pts);
    double? altOf(TrackPoint p) => baro ? (p.baroAlt ?? p.gpsAlt) : p.gpsAlt;
    var lo = 0, hi = 0;
    var sum = 0.0;
    var n = 0;
    for (var i = 0; i < pts.length; i++) {
      final t = pts[i].time;
      while (hi < pts.length && !pts[hi].time.isAfter(t.add(half))) {
        final a = altOf(pts[hi]);
        if (a != null) {
          sum += a;
          n++;
        }
        hi++;
      }
      while (pts[lo].time.isBefore(t.subtract(half))) {
        final a = altOf(pts[lo]);
        if (a != null) {
          sum -= a;
          n--;
        }
        lo++;
      }
      out[i] = n == 0 ? null : sum / n;
    }
    return out;
  }

  /// Speed per point in m/s: device speed if reported, else over the neighbours.
  List<double> _speeds(List<TrackPoint> pts) {
    final out = List<double>.filled(pts.length, 0);
    for (var i = 0; i < pts.length; i++) {
      final s = pts[i].speed;
      // 0 is usually "not measured" (network location); standing still gives
      // about 0 from the neighbours too.
      if (s != null && s > 0) {
        out[i] = s;
        continue;
      }
      final a = pts[math.max(0, i - 1)], b = pts[math.min(pts.length - 1, i + 1)];
      final dt = b.time.difference(a.time).inMilliseconds / 1000;
      out[i] = dt <= 0 ? 0 : haversineM(a.lon, a.lat, b.lon, b.lat) / dt;
    }
    return out;
  }

  // -- lifts ---------------------------------------------------------------------------

  /// A ride is a stretch of points close to one lift line whose position along
  /// the line moves from the bottom to the top. Skiing under a lift goes the
  /// other way; a flat lift (G-Link) still counts.
  List<Segment> _liftRides(List<TrackPoint> pts, List<double?> alt) {
    final candidates = <_Ride>[];
    final active = <int, _Ride>{};
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i];
      for (var li = 0; li < geo.lifts.length; li++) {
        final lift = geo.lifts[li];
        final ride = active[li];
        if (!lift.line.near(p.lon, p.lat, settings.liftMaxDistanceM)) {
          if (ride != null && p.time.difference(ride.lastTime).inSeconds > 60) {
            candidates.add(active.remove(li)!);
          }
          continue;
        }
        final proj = lift.line.project(p.lon, p.lat);
        if (proj.distanceM > settings.liftMaxDistanceM) {
          if (ride != null && p.time.difference(ride.lastTime).inSeconds > 60) {
            candidates.add(active.remove(li)!);
          }
          continue;
        }
        final f = proj.fraction;
        if (ride != null &&
            f >= ride.maxF - 0.03 &&
            p.time.difference(ride.lastTime).inSeconds <= 120) {
          ride.add(i, f, p.time);
        } else {
          if (ride != null) candidates.add(ride);
          active[li] = _Ride(li, i, f, p.time);
        }
      }
    }
    candidates.addAll(active.values);

    final rides = <Segment>[];
    for (final r in candidates) {
      // Trim waiting at the bottom and standing at the top.
      final fStart = r.fs.first, fEnd = r.maxF;
      if (fEnd - fStart < settings.liftMinProgress) continue;
      // ~10 m along the line counts as "not moving yet / any more".
      final length = geo.lifts[r.lift].line.lengthM;
      final tol = length <= 0 ? 0.02 : math.min(0.02, 10 / length);
      var a = 0;
      while (a < r.fs.length - 1 && r.fs[a + 1] <= fStart + tol) {
        a++;
      }
      var b = r.fs.length - 1;
      while (b > a && r.fs[b - 1] >= fEnd - tol) {
        b--;
      }
      final i0 = r.idx[a], i1 = r.idx[b];
      final duration = pts[i1].time.difference(pts[i0].time);
      if (duration < settings.liftMinDuration) continue;
      final lift = geo.lifts[r.lift];
      final up = (alt[i1] != null && alt[i0] != null) ? alt[i1]! - alt[i0]! : 0.0;
      // Skiing past a short lift in its direction is not a ride: you would go down.
      if (up < -settings.liftMaxDropM) continue;
      if (lift.line.lengthM * (fEnd - fStart) < settings.liftMinLengthM) continue;
      rides.add(Segment(
        type: SegmentType.lift,
        start: pts[i0].time,
        end: pts[i1].time,
        name: lift.name,
        verticalM: math.max(0, up),
        distanceM: lift.line.lengthM * (fEnd - fStart),
        firstIndex: i0,
        lastIndex: i1,
      ));
    }

    // Overlapping candidates (parallel lifts): keep the one that covers more.
    // A short overlap is a change at a mid station (Spacejet 1 -> 2): keep both.
    rides.sort((x, y) => y.duration.compareTo(x.duration));
    final chosen = <Segment>[];
    for (final r in rides) {
      final overlaps = chosen.any((c) {
        final from = r.start.isAfter(c.start) ? r.start : c.start;
        final to = r.end.isBefore(c.end) ? r.end : c.end;
        return to.difference(from) > const Duration(seconds: 45);
      });
      if (!overlaps) chosen.add(r);
    }
    chosen.sort((x, y) => x.firstIndex.compareTo(y.firstIndex));
    // Where two rides still touch, the first ends where the next begins.
    for (var i = 0; i + 1 < chosen.length; i++) {
      final a = chosen[i], b = chosen[i + 1];
      if (a.lastIndex > b.firstIndex) {
        chosen[i] = Segment(
          type: a.type,
          start: a.start,
          end: b.start,
          name: a.name,
          verticalM: a.verticalM,
          distanceM: a.distanceM,
          firstIndex: a.firstIndex,
          lastIndex: b.firstIndex,
        );
      }
    }
    return chosen;
  }

  double _distToLiftBottom(Segment ride, LonLat c) {
    final lift = geo.lifts.firstWhere((l) => l.name == ride.name);
    return haversineM(c.lon, c.lat, lift.line.first.lon, lift.line.first.lat);
  }

  // -- standing still ------------------------------------------------------------------

  /// Index ranges where the skier hardly moves, outside lift rides. Long gaps
  /// without fixes at (almost) the same place also count: the GPS is switched
  /// off while standing still to save battery.
  List<(int, int)> _stillSpans(List<TrackPoint> pts, List<double> speed, List<Segment> lifts) {
    bool inLift(int i) => lifts.any((l) => i > l.firstIndex && i < l.lastIndex);
    const half = Duration(seconds: 10);
    final still = List<bool>.filled(pts.length, false);
    var lo = 0, hi = 0;
    for (var i = 0; i < pts.length; i++) {
      final t = pts[i].time;
      while (hi < pts.length - 1 && !pts[hi + 1].time.isAfter(t.add(half))) {
        hi++;
      }
      while (pts[lo].time.isBefore(t.subtract(half))) {
        lo++;
      }
      final dt = pts[hi].time.difference(pts[lo].time).inMilliseconds / 1000;
      final v = dt <= 0
          ? speed[i]
          : haversineM(pts[lo].lon, pts[lo].lat, pts[hi].lon, pts[hi].lat) / dt;
      still[i] = v < settings.stillSpeedMs && !inLift(i);
    }
    for (var i = 1; i < pts.length; i++) {
      final gap = pts[i].time.difference(pts[i - 1].time);
      if (gap.inSeconds > 30 &&
          haversineM(pts[i - 1].lon, pts[i - 1].lat, pts[i].lon, pts[i].lat) < 50) {
        still[i - 1] = still[i] = true;
      }
    }

    final spans = <(int, int)>[];
    int? start;
    for (var i = 0; i <= pts.length; i++) {
      final s = i < pts.length && still[i];
      if (s && start == null) start = i;
      if (!s && start != null) {
        final end = i - 1;
        // Merge with the previous span when the break is short (a few steps).
        if (spans.isNotEmpty && pts[start].time.difference(pts[spans.last.$2].time).inSeconds <= 15) {
          spans[spans.length - 1] = (spans.last.$1, end);
        } else {
          spans.add((start, end));
        }
        start = null;
      }
    }
    _still = still;
    return spans.where((s) => pts[s.$2].time.difference(pts[s.$1].time).inSeconds >= 20).toList();
  }

  LonLat _centroid(List<TrackPoint> pts, int a, int b) {
    var lon = 0.0, lat = 0.0;
    for (var i = a; i <= b; i++) {
      lon += pts[i].lon;
      lat += pts[i].lat;
    }
    final n = b - a + 1;
    return LonLat(lon / n, lat / n);
  }

  // -- runs ----------------------------------------------------------------------------

  Segment? _maybeRun(List<TrackPoint> pts, List<double?> alt, List<double> speed, int a, int b) {
    if (b - a < 2) return null;
    var distance = 0.0;
    for (var i = a + 1; i <= b; i++) {
      // GPS jitter while standing still is not distance skied.
      if (_still[i - 1] && _still[i]) continue;
      distance += haversineM(pts[i - 1].lon, pts[i - 1].lat, pts[i].lon, pts[i].lat);
    }
    final drop = (alt[a] != null && alt[b] != null) ? alt[a]! - alt[b]! : 0.0;
    if (drop < settings.runMinDropM || distance < settings.runMinDistanceM) return null;

    final pistes = _pistes(pts, a, b);
    return Segment(
      type: SegmentType.run,
      start: pts[a].time,
      end: pts[b].time,
      pistes: pistes.$1,
      pisteClass: pistes.$2,
      distanceM: distance,
      // Every descent inside the run counts, also after a short climb (like
      // other ski apps); wobbles under [descentStepM] do not.
      verticalM: descentM(alt.sublist(a, b + 1)),
      topSpeedKmh: _topSpeed(pts, speed, a, b) * 3.6,
      firstIndex: a,
      lastIndex: b,
    );
  }

  /// Sum of all descents in [alt] (smoothed altitudes; nulls skipped), with
  /// hysteresis: a turn from down to up or back only counts once the altitude
  /// moved [step] metres the other way, so noise adds nothing.
  static double descentM(List<double?> alt, {double step = descentStepM}) {
    final values = alt.whereType<double>();
    if (values.isEmpty) return 0;
    var peak = values.first, trough = values.first;
    var down = false;
    var total = 0.0;
    for (final v in values.skip(1)) {
      if (!down) {
        if (v > peak) {
          peak = v;
        } else if (peak - v >= step) {
          down = true;
          trough = v;
        }
      } else {
        if (v < trough) {
          trough = v;
        } else if (v - trough >= step) {
          total += peak - trough;
          down = false;
          peak = v;
        }
      }
    }
    if (down) total += peak - trough;
    return total;
  }

  static const descentStepM = 3.0;

  /// Highest speed held for the whole window. Uses the accurate fixes
  /// (≤ [AnalysisSettings.topSpeedMaxAccuracyM]) when the phone gives them;
  /// many phones stay around 10–20 m on the mountain, then every kept fix
  /// counts (they were already filtered by [AnalysisSettings.maxAccuracyM]).
  double _topSpeed(List<TrackPoint> pts, List<double> speed, int a, int b) {
    final strict = _topSpeedWith(pts, speed, a, b, settings.topSpeedMaxAccuracyM);
    return strict > 0 ? strict : _topSpeedWith(pts, speed, a, b, settings.maxAccuracyM);
  }

  double _topSpeedWith(List<TrackPoint> pts, List<double> speed, int a, int b, double maxAccuracyM) {
    final window = settings.topSpeedWindow - const Duration(seconds: 1);
    // Fixes in the window may be up to this far apart (some phones give a
    // fix every 2 s, also when asked for 1 s).
    const maxGap = Duration(milliseconds: 2500);
    var best = 0.0;
    for (var i = a; i <= b; i++) {
      var minV = double.infinity;
      var j = i;
      var ok = true;
      while (j <= b) {
        final acc = pts[j].accuracy ?? 0;
        if (acc > maxAccuracyM || (j > i && pts[j].time.difference(pts[j - 1].time) > maxGap)) {
          ok = false;
          break;
        }
        minV = math.min(minV, speed[j]);
        if (pts[j].time.difference(pts[i].time) >= window) break;
        j++;
      }
      if (!ok || j > b) continue;
      best = math.max(best, minV);
    }
    return best;
  }

  /// Piste names in order (each seen on at least a few points) and the main class.
  (List<String>, String?) _pistes(List<TrackPoint> pts, int a, int b) {
    final counts = <String, int>{};
    final classCounts = <String, int>{};
    final order = <String>[];
    for (var i = a; i <= b; i += 2) {
      final p = geo.nearestPiste(pts[i].lon, pts[i].lat, maxM: settings.pisteMaxDistanceM);
      final label = p?.label;
      if (p == null || label == null) continue;
      counts[label] = (counts[label] ?? 0) + 1;
      classCounts[p.pisteClass] = (classCounts[p.pisteClass] ?? 0) + 1;
      if (order.isEmpty || order.last != label) order.add(label);
    }
    final names = <String>[];
    for (final n in order) {
      if ((counts[n] ?? 0) >= 4 && (names.isEmpty || names.last != n)) names.add(n);
    }
    final mainClass = classCounts.entries.isEmpty
        ? null
        : (classCounts.entries.toList()..sort((x, y) => y.value.compareTo(x.value))).first.key;
    return (names, mainClass);
  }
}

class _Ride {
  _Ride(this.lift, int i, double f, DateTime t)
      : lastTime = t,
        maxF = f {
    idx.add(i);
    fs.add(f);
  }

  final int lift;
  final List<int> idx = [];
  final List<double> fs = [];
  DateTime lastTime;
  double maxF;

  void add(int i, double f, DateTime t) {
    idx.add(i);
    fs.add(f);
    lastTime = t;
    maxF = math.max(maxF, f);
  }
}
