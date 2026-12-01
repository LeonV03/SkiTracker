import 'area_geo.dart';
import 'day_analysis.dart';
import 'track_point.dart';

/// One full descent of one piste, top to bottom: the time counts for the
/// piste competitions in the group (like a Strava segment).
class PisteEffort {
  const PisteEffort({
    required this.pisteId,
    required this.label,
    required this.pisteClass,
    required this.lengthM,
    required this.start,
    required this.end,
  });

  /// OSM id of the piste way: the same on every phone with this area package.
  final String pisteId;
  final String label;
  final String pisteClass;
  final double lengthM;
  final DateTime start;
  final DateTime end;

  double get seconds => end.difference(start).inMilliseconds / 1000;

  /// Average speed between the start and finish gates.
  double get avgKmh => seconds <= 0 ? 0 : lengthM * _gateSpan / seconds * 3.6;

  Map<String, dynamic> toJson() => {
        'piste_id': pisteId,
        'piste_name': label,
        'piste_class': pisteClass,
        'length_m': lengthM.round(),
        'started_at': start.toUtc().toIso8601String(),
        'seconds': (seconds * 10).round() / 10,
      };

  static PisteEffort? fromJson(Map<String, dynamic> j) {
    final start = DateTime.tryParse(j['started_at'] as String? ?? '');
    final secs = (j['seconds'] as num?)?.toDouble();
    if (start == null || secs == null) return null;
    return PisteEffort(
      pisteId: j['piste_id'] as String,
      label: j['piste_name'] as String,
      pisteClass: j['piste_class'] as String? ?? 'unknown',
      lengthM: (j['length_m'] as num).toDouble(),
      start: start,
      end: start.add(Duration(milliseconds: (secs * 1000).round())),
    );
  }
}

/// Start and finish lines: 5 % in from each end of the piste, so a fix a
/// little before the real start or after the end does not matter.
const _gate = 0.05;
const _gateSpan = 1 - 2 * _gate;

/// Rules for an effort to count. Deliberately strict: a time is only fair
/// when everyone rode the same stretch.
class EffortSettings {
  const EffortSettings({
    this.minLengthM = 250,
    this.maxDistanceM = 30,
    this.maxGap = const Duration(seconds: 20),
    this.maxOffPiste = 0.15,
    this.maxBackwards = 0.1,
    this.maxAvgKmh = 110,
  });

  /// Shorter piste pieces are not worth a competition.
  final double minLengthM;

  /// A fix this close to the piste line counts as on the piste.
  final double maxDistanceM;

  /// Longer without a fix on the piste: you left it.
  final Duration maxGap;

  /// Share of fixes between start and finish that may be off the line.
  final double maxOffPiste;

  /// How far (as a fraction of the piste) you may go back up the line.
  final double maxBackwards;

  /// Faster than this on average is a GPS error.
  final double maxAvgKmh;
}

/// Finds full piste descents inside the runs of a day. Each effort lies
/// within one run, so a stop (a pause splits a run) never counts.
List<List<PisteEffort>> pisteEffortsPerRun(
  DayAnalysis day,
  AreaGeo geo, {
  EffortSettings settings = const EffortSettings(),
}) {
  final pistes = [
    for (final p in geo.pistes)
      if (p.label != null && p.osmId.isNotEmpty && !p.isArea && p.line.lengthM >= settings.minLengthM) p,
  ];
  return [
    for (final run in day.runs)
      [
        for (final p in pistes) ?_effort(day.points, run, p, settings),
      ]..sort((a, b) => a.start.compareTo(b.start)),
  ];
}

PisteEffort? _effort(List<TrackPoint> pts, Segment run, PisteLine piste, EffortSettings s) {
  final idx = <int>[];
  final frac = <double>[];
  for (var i = run.firstIndex; i <= run.lastIndex; i++) {
    final p = pts[i];
    if (!piste.line.near(p.lon, p.lat, s.maxDistanceM)) continue;
    final proj = piste.line.project(p.lon, p.lat);
    if (proj.distanceM > s.maxDistanceM) continue;
    idx.add(i);
    frac.add(proj.fraction);
  }
  if (idx.length < 5) return null;

  // Direction of travel along the line (OSM draws most pistes downhill, not all).
  final down = frac.last >= frac.first;
  double along(double f) => down ? f : 1 - f;
  final g = [for (final f in frac) along(f)];

  // Last fix before the start gate, then the first one past the finish gate.
  var k0 = -1;
  for (var k = 0; k < g.length && g[k] < 1 - _gate; k++) {
    if (g[k] <= _gate) k0 = k;
  }
  if (k0 < 0 || k0 == g.length - 1) return null;
  var k1 = -1;
  for (var k = k0 + 1; k < g.length; k++) {
    if (g[k] >= 1 - _gate) {
      k1 = k;
      break;
    }
  }
  if (k1 < 0) return null;

  // Stayed on the piste the whole way: no long gaps, no detours, no climbing back.
  var best = g[k0];
  for (var k = k0 + 1; k <= k1; k++) {
    if (pts[idx[k]].time.difference(pts[idx[k - 1]].time) > s.maxGap) return null;
    if (g[k] < best - s.maxBackwards) return null;
    if (g[k] > best) best = g[k];
  }
  final between = idx[k1] - idx[k0] + 1;
  final onPiste = k1 - k0 + 1;
  if (between - onPiste > between * s.maxOffPiste) return null;

  // Cross the gates exactly, between the two fixes on either side.
  DateTime cross(int k, double gate) {
    final a = g[k], b = g[k + 1];
    final ta = pts[idx[k]].time, tb = pts[idx[k + 1]].time;
    final t = b == a ? 0.0 : ((gate - a) / (b - a)).clamp(0.0, 1.0);
    return ta.add(Duration(milliseconds: (tb.difference(ta).inMilliseconds * t).round()));
  }

  final start = cross(k0, _gate);
  final end = cross(k1 - 1, 1 - _gate);
  final effort = PisteEffort(
    pisteId: piste.osmId,
    label: piste.label!,
    pisteClass: piste.pisteClass,
    lengthM: piste.line.lengthM,
    start: start,
    end: end,
  );
  if (effort.seconds <= 0 || effort.avgKmh > s.maxAvgKmh) return null;
  return effort;
}
