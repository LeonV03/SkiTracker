/// Status shown to friends; matches the check on `live_positions.status`.
enum LiveStatus {
  piste('In de afdaling'),
  lift('In de lift'),
  hut('In een hut'),
  pauze('Pauze');

  const LiveStatus(this.label);

  final String label;

  static LiveStatus? parse(String? s) => values.where((v) => v.name == s).firstOrNull;
}

/// One row of `live_positions`.
class LivePosition {
  const LivePosition({
    required this.userId,
    required this.groupId,
    required this.lat,
    required this.lon,
    required this.status,
    required this.recordedAt,
    this.speedKmh,
  });

  final String userId;
  final String groupId;
  final double lat;
  final double lon;
  final LiveStatus status;
  final double? speedKmh;
  final DateTime recordedAt;

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'group_id': groupId,
        'lat': lat,
        'lon': lon,
        'status': status.name,
        'speed_kmh': speedKmh,
        'recorded_at': recordedAt.toUtc().toIso8601String(),
      };

  static LivePosition? fromJson(Map<String, dynamic> j) {
    final status = LiveStatus.parse(j['status'] as String?);
    final at = DateTime.tryParse(j['recorded_at'] as String? ?? '');
    if (status == null || at == null || j['lat'] == null || j['lon'] == null) return null;
    return LivePosition(
      userId: j['user_id'] as String,
      groupId: j['group_id'] as String,
      lat: (j['lat'] as num).toDouble(),
      lon: (j['lon'] as num).toDouble(),
      status: status,
      speedKmh: (j['speed_kmh'] as num?)?.toDouble(),
      recordedAt: at,
    );
  }
}

/// One row of the `leaderboard` function.
class LeaderboardRow {
  const LeaderboardRow({
    required this.userId,
    required this.name,
    required this.color,
    required this.topSpeedKmh,
    required this.distanceKm,
    required this.verticalM,
    required this.runs,
  });

  final String userId;
  final String name;
  final String color;
  final double topSpeedKmh;
  final double distanceKm;
  final double verticalM;
  final int runs;

  factory LeaderboardRow.fromJson(Map<String, dynamic> j) => LeaderboardRow(
        userId: j['user_id'] as String,
        name: j['name'] as String,
        color: j['color'] as String,
        topSpeedKmh: (j['top_speed_kmh'] as num?)?.toDouble() ?? 0,
        distanceKm: (j['distance_km'] as num?)?.toDouble() ?? 0,
        verticalM: (j['vertical_m'] as num?)?.toDouble() ?? 0,
        runs: (j['runs'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'name': name,
        'color': color,
        'top_speed_kmh': topSpeedKmh,
        'distance_km': distanceKm,
        'vertical_m': verticalM,
        'runs': runs,
      };
}

/// One row of the `piste_ranking` function: someone's best time on one piste.
class PisteRankRow {
  const PisteRankRow({
    required this.pisteId,
    required this.pisteName,
    required this.pisteClass,
    required this.lengthM,
    required this.userId,
    required this.name,
    required this.color,
    required this.bestSeconds,
    required this.attempts,
  });

  final String pisteId;
  final String pisteName;
  final String pisteClass;
  final double lengthM;
  final String userId;
  final String name;
  final String color;
  final double bestSeconds;
  final int attempts;

  double get avgKmh => bestSeconds <= 0 ? 0 : lengthM * 0.9 / bestSeconds * 3.6;

  factory PisteRankRow.fromJson(Map<String, dynamic> j) => PisteRankRow(
        pisteId: j['piste_id'] as String,
        pisteName: j['piste_name'] as String,
        pisteClass: j['piste_class'] as String? ?? 'unknown',
        lengthM: (j['length_m'] as num?)?.toDouble() ?? 0,
        userId: j['user_id'] as String,
        name: j['name'] as String,
        color: j['color'] as String,
        bestSeconds: (j['best_seconds'] as num).toDouble(),
        attempts: (j['attempts'] as num?)?.toInt() ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'piste_id': pisteId,
        'piste_name': pisteName,
        'piste_class': pisteClass,
        'length_m': lengthM,
        'user_id': userId,
        'name': name,
        'color': color,
        'best_seconds': bestSeconds,
        'attempts': attempts,
      };
}

/// The ranking of one piste: fastest first.
class PisteCompetition {
  const PisteCompetition({
    required this.pisteId,
    required this.name,
    required this.pisteClass,
    required this.lengthM,
    required this.entries,
  });

  final String pisteId;
  final String name;
  final String pisteClass;
  final double lengthM;
  final List<PisteRankRow> entries;

  PisteRankRow get leader => entries.first;

  /// 1-based place of [userId], or null when they have no time here.
  int? placeOf(String? userId) {
    final i = entries.indexWhere((e) => e.userId == userId);
    return i < 0 ? null : i + 1;
  }

  /// Groups rows per piste. Most contested pistes first, then by name.
  static List<PisteCompetition> fromRows(List<PisteRankRow> rows) {
    final byPiste = <String, List<PisteRankRow>>{};
    for (final r in rows) {
      byPiste.putIfAbsent(r.pisteId, () => []).add(r);
    }
    final out = [
      for (final e in byPiste.entries)
        PisteCompetition(
          pisteId: e.key,
          name: e.value.first.pisteName,
          pisteClass: e.value.first.pisteClass,
          lengthM: e.value.first.lengthM,
          entries: [...e.value]..sort((a, b) => a.bestSeconds.compareTo(b.bestSeconds)),
        ),
    ];
    out.sort((a, b) {
      final n = b.entries.length.compareTo(a.entries.length);
      return n != 0 ? n : a.name.compareTo(b.name);
    });
    return out;
  }
}

/// A place and time to meet the group ("12:30 · Birkhahnalm").
class Meetup {
  const Meetup({
    required this.id,
    required this.groupId,
    required this.lat,
    required this.lon,
    required this.place,
    required this.meetAt,
    this.note,
    this.createdBy,
    this.seenBy = const {},
  });

  /// Made on the phone (uuid), so sending twice keeps one meetup.
  final String id;
  final String groupId;
  final double lat;
  final double lon;
  final String place;
  final DateTime meetAt;
  final String? note;

  /// Null until the server has it.
  final String? createdBy;

  /// Members who tapped "Gezien" (the creator counts without tapping).
  final Set<String> seenBy;

  /// Has [userId] seen it? The creator always has.
  bool seenByUser(String userId) => userId == createdBy || seenBy.contains(userId);

  Meetup withSeen(String userId) => Meetup(
        id: id,
        groupId: groupId,
        lat: lat,
        lon: lon,
        place: place,
        meetAt: meetAt,
        note: note,
        createdBy: createdBy,
        seenBy: {...seenBy, userId},
      );

  /// The row for the `meetups` table (without who has seen it).
  Map<String, dynamic> toRow() => toJson()..remove('seen_by');

  /// Shown until an hour after the time.
  bool isCurrent(DateTime now) => meetAt.isAfter(now.subtract(const Duration(hours: 1)));

  Map<String, dynamic> toJson() => {
        'id': id,
        'group_id': groupId,
        'lat': lat,
        'lon': lon,
        'place': place,
        'meet_at': meetAt.toUtc().toIso8601String(),
        'note': note,
        if (createdBy != null) 'created_by': createdBy,
        'seen_by': seenBy.toList()..sort(),
      };

  static Meetup? fromJson(Map<String, dynamic> j) {
    final at = DateTime.tryParse(j['meet_at'] as String? ?? '');
    if (at == null || j['lat'] == null || j['lon'] == null) return null;
    return Meetup(
      id: j['id'] as String,
      groupId: j['group_id'] as String,
      lat: (j['lat'] as num).toDouble(),
      lon: (j['lon'] as num).toDouble(),
      place: j['place'] as String? ?? 'Afspreekpunt',
      meetAt: at,
      note: j['note'] as String?,
      createdBy: j['created_by'] as String?,
      seenBy: {
        // From the phone's cache: a list of ids.
        for (final id in j['seen_by'] as List? ?? const []) if (id is String) id,
        // From the server: the embedded meetup_seen rows.
        for (final r in j['meetup_seen'] as List? ?? const [])
          if (r is Map && r['user_id'] is String) r['user_id'] as String,
      },
    );
  }
}

/// Stops a Realtime subscription.
typedef Unsubscribe = Future<void> Function();

/// Server calls for sharing with the group. All throw GroupException on failure.
abstract interface class LiveBackend {
  /// Upsert on (user_id, client_id); sending twice is safe.
  Future<void> upsertRuns(List<Map<String, dynamic>> runs);

  Future<void> deleteRuns(List<String> clientIds);

  Future<void> setSharing(String groupId, bool sharing);

  Future<void> upsertLivePosition(LivePosition position);

  /// Positions of the group that you may see (RLS: only members who share).
  Future<List<LivePosition>> livePositions(String groupId);

  /// Realtime changes to `live_positions` of the group. Only while the map is open.
  /// [onRemove] gets the user id of a deleted row (sharing paused, left the group).
  Future<Unsubscribe> watchLivePositions(
    String groupId,
    void Function(LivePosition) onChange, {
    void Function(String userId)? onRemove,
  });

  Future<List<LeaderboardRow>> leaderboard(String groupId, DateTime from, DateTime to);

  /// Best time per member per piste (piste competitions).
  Future<List<PisteRankRow>> pisteRanking(String groupId, DateTime from, DateTime to);

  /// Meetups of the group from [since] on.
  Future<List<Meetup>> meetups(String groupId, DateTime since);

  /// Insert or replace on id (sending twice is safe).
  Future<void> upsertMeetup(Meetup meetup);

  Future<void> deleteMeetup(String id);

  /// "Gezien": I saw this meetup. Sending twice is safe.
  Future<void> markMeetupSeen(String meetupId);

  /// Calls [onChange] when a meetup of the group is added, changed or removed.
  /// Only while the map is open, like the live positions.
  Future<Unsubscribe> watchMeetups(String groupId, void Function() onChange);
}
