import '../../data/remote/group_models.dart';
import '../../data/remote/live_models.dart';

/// A fun prize in the vacation report: one winner per award.
class Award {
  const Award({required this.emoji, required this.title, required this.winner, required this.value, required this.why});

  final String emoji;
  final String title;
  final ReportRow winner;

  /// "84 km/u", "07:58"
  final String value;

  /// One line: what it is for.
  final String why;
}

/// Everything the report shows, worked out from the server rows.
class VacationReport {
  VacationReport(List<ReportRow> rows, {List<PisteRankRow> pistes = const []})
      : members = [...rows]..sort((a, b) => b.distanceKm.compareTo(a.distanceKm)),
        pisteWins = _pisteWins(pistes) {
    awards = _awards();
  }

  /// Sorted by distance, most first: the main ranking.
  final List<ReportRow> members;

  /// Piste competitions won per member (fastest of the group on that piste).
  final Map<String, int> pisteWins;
  late final List<Award> awards;

  bool get isEmpty => members.every((m) => m.runs == 0);

  double get totalKm => members.fold(0.0, (t, m) => t + m.distanceKm);
  double get totalVerticalM => members.fold(0.0, (t, m) => t + m.verticalM);
  int get totalRuns => members.fold(0, (t, m) => t + m.runs);
  int get days => members.fold(0, (t, m) => m.days > t ? m.days : t);

  /// Top three by distance, for the podium.
  List<ReportRow> get podium => [for (final m in members.take(3)) if (m.distanceKm > 0) m];

  /// "Samen 3,4 keer de Mount Everest" and friends: a few fun comparisons.
  List<String> get comparisons {
    final out = <String>[];
    final km = totalKm, up = totalVerticalM;
    if (km >= 42.195) out.add('Samen ${_times(km / 42.195)} een marathon geskied');
    if (km >= 100) {
      out.add(km >= 500
          ? 'Samen verder dan Amsterdam – Parijs (500 km): ${_times(km / 500)}'
          : 'Samen ${(km / 500 * 100).round()}% van Amsterdam – Parijs');
    }
    if (up >= 8849) {
      out.add('Samen ${_times(up / 8849)} de Mount Everest naar beneden');
    } else if (up >= 330) {
      out.add('Samen ${_times(up / 330)} de Eiffeltoren af');
    }
    return out;
  }

  static String _times(double x) => x >= 10 ? '${x.round()} keer' : '${x.toStringAsFixed(1).replaceAll('.', ',')} keer';

  static Map<String, int> _pisteWins(List<PisteRankRow> rows) {
    final best = <String, PisteRankRow>{};
    for (final r in rows) {
      final cur = best[r.pisteId];
      if (r.bestSeconds > 0 && (cur == null || r.bestSeconds < cur.bestSeconds)) best[r.pisteId] = r;
    }
    final wins = <String, int>{};
    for (final r in best.values) {
      wins[r.userId] = (wins[r.userId] ?? 0) + 1;
    }
    return wins;
  }

  List<Award> _awards() {
    final out = <Award>[];

    void most(String emoji, String title, String why, double Function(ReportRow) of, String Function(ReportRow) show) {
      final w = _best(members, (a, b) => of(b).compareTo(of(a)));
      if (w != null && of(w) > 0) out.add(Award(emoji: emoji, title: title, winner: w, value: show(w), why: why));
    }

    most('🚀', 'Snelheidsduivel', 'Hoogste topsnelheid', (m) => m.topSpeedKmh, (m) => '${m.topSpeedKmh.round()} km/u');
    most('🛣️', 'Kilometervreter', 'Meeste kilometers op de piste', (m) => m.distanceKm,
        (m) => '${m.distanceKm.toStringAsFixed(1).replaceAll('.', ',')} km');
    most('⛰️', 'Hoogtemeterkoning', 'Meeste hoogtemeters naar beneden', (m) => m.verticalM,
        (m) => '${_thousands(m.verticalM.round())} m');
    most('🔁', 'Runmachine', 'Meeste runs', (m) => m.runs.toDouble(), (m) => '${m.runs} runs');
    most('🏁', 'Lange adem', 'Langste run in één keer', (m) => m.longestRunM,
        (m) => '${(m.longestRunM / 1000).toStringAsFixed(1).replaceAll('.', ',')} km');
    final pk = _best(members, (a, b) => (pisteWins[b.userId] ?? 0).compareTo(pisteWins[a.userId] ?? 0));
    if (pk != null && (pisteWins[pk.userId] ?? 0) > 0) {
      final n = pisteWins[pk.userId]!;
      out.add(Award(
          emoji: '👑', title: 'Pistekoning', winner: pk, value: '$n ${n == 1 ? 'piste' : 'pistes'}',
          why: 'Snelste van de groep op de meeste pistes'));
    }
    final early = _best(
        [for (final m in members) if (m.firstStartMin != null && m.runs > 0) m],
        (a, b) => a.firstStartMin!.compareTo(b.firstStartMin!));
    if (early != null) {
      final t = early.firstStartMin!;
      out.add(Award(
          emoji: '🐓', title: 'Vroege vogel', winner: early,
          value: '${(t ~/ 60).toString().padLeft(2, '0')}:${(t % 60).toString().padLeft(2, '0')}',
          why: 'Vroegste eerste run van de dag'));
    }
    most('📅', 'Doorzetter', 'Meeste dagen op de piste', (m) => m.days.toDouble(),
        (m) => '${m.days} ${m.days == 1 ? 'dag' : 'dagen'}');
    return out;
  }

  /// The first after sorting; ties go to the name that comes first.
  static ReportRow? _best(List<ReportRow> list, int Function(ReportRow, ReportRow) compare) {
    if (list.isEmpty) return null;
    final sorted = [...list]..sort((a, b) {
        final c = compare(a, b);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
    return sorted.first;
  }

  static String _thousands(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return b.toString();
  }
}
