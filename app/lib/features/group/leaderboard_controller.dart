import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/local/settings_store.dart';
import '../../data/remote/group_models.dart';
import '../../data/remote/live_models.dart';
import 'group_controller.dart';

enum LeaderboardPeriod {
  today('Vandaag'),
  trip('Hele vakantie');

  const LeaderboardPeriod(this.label);

  final String label;
}

enum LeaderboardMetric {
  speed('Snelheid'),
  km('Km'),

  /// Piste competitions instead of rows per member.
  pistes('Pistes');

  const LeaderboardMetric(this.label);

  final String label;

  double valueOf(LeaderboardRow r) => switch (this) {
        speed => r.topSpeedKmh,
        km => r.distanceKm,
        pistes => r.topSpeedKmh,
      };
}

/// Time range of a period. Today is the local calendar day; the trip runs
/// over the group's dates, or over everything when the group has none.
(DateTime from, DateTime to) periodRange(LeaderboardPeriod period, Group group, DateTime now) {
  final local = now.toLocal();
  final today = DateTime(local.year, local.month, local.day);
  return switch (period) {
    LeaderboardPeriod.today => (today, today.add(const Duration(days: 1))),
    LeaderboardPeriod.trip => (
        group.startsOn ?? DateTime.utc(2000),
        group.endsOn == null
            ? today.add(const Duration(days: 1))
            : DateTime(group.endsOn!.year, group.endsOn!.month, group.endsOn!.day + 1),
      ),
  };
}

/// Leaderboard via the `leaderboard` function; the last result is kept on the
/// phone so it also shows without signal.
class LeaderboardController extends ChangeNotifier {
  LeaderboardController({required this.group, required this.settings, this.backend, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final GroupController group;
  final SettingsStore settings;
  final LiveBackend? backend;
  final DateTime Function() _now;

  LeaderboardPeriod period = LeaderboardPeriod.today;
  LeaderboardMetric metric = LeaderboardMetric.speed;

  List<LeaderboardRow> _rows = const [];
  List<PisteRankRow> _pisteRows = const [];
  bool loading = false;

  /// Piste competitions of the same period, most contested first.
  List<PisteCompetition> get competitions => PisteCompetition.fromRows(_pisteRows);

  /// True when [rows] come from the phone's cache (no connection).
  bool fromCache = false;
  DateTime? updatedAt;

  /// Sorted by the chosen metric, best first.
  List<LeaderboardRow> get rows {
    final sorted = List.of(_rows)..sort((a, b) => metric.valueOf(b).compareTo(metric.valueOf(a)));
    return sorted;
  }

  void setMetric(LeaderboardMetric m) {
    metric = m;
    notifyListeners();
  }

  Future<void> setPeriod(LeaderboardPeriod p) async {
    period = p;
    notifyListeners();
    await refresh();
  }

  String _cacheKey(Group g) => '${g.id}_${period.name}';

  Future<void> refresh() async {
    final g = group.group;
    if (g == null) {
      _rows = const [];
      _pisteRows = const [];
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    final key = _cacheKey(g);
    try {
      final b = backend;
      if (b == null) throw GroupException.notConfigured;
      final (from, to) = periodRange(period, g, _now());
      _rows = await b.leaderboard(g.id, from, to);
      try {
        _pisteRows = await b.pisteRanking(g.id, from, to);
      } on GroupException catch (e) {
        // Offline: fall back to the cache like the leaderboard. A server
        // without piste_ranking yet must not hide the leaderboard itself.
        if (e.message == GroupException.offline.message) rethrow;
        _pisteRows = const [];
      }
      fromCache = false;
      updatedAt = _now();
      await settings.writeLeaderboard(
        key,
        jsonEncode({
          'at': updatedAt!.toIso8601String(),
          'rows': [for (final r in _rows) r.toJson()],
          'pistes': [for (final r in _pisteRows) r.toJson()],
        }),
      );
    } on GroupException {
      await _loadCache(key);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _loadCache(String key) async {
    final raw = await settings.readLeaderboard(key);
    if (raw == null) {
      _rows = const [];
      _pisteRows = const [];
      fromCache = true;
      updatedAt = null;
      return;
    }
    final j = jsonDecode(raw) as Map<String, dynamic>;
    _rows = [for (final r in j['rows'] as List) LeaderboardRow.fromJson(r as Map<String, dynamic>)];
    _pisteRows = [
      for (final r in (j['pistes'] as List?) ?? const []) PisteRankRow.fromJson(r as Map<String, dynamic>),
    ];
    updatedAt = DateTime.tryParse(j['at'] as String? ?? '');
    fromCache = true;
  }
}
