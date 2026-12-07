import 'package:skitracker/data/local/settings_store.dart';
import 'package:skitracker/data/remote/group_backend.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/data/remote/live_models.dart';
import 'package:skitracker/features/group/group_controller.dart';

/// In-memory server with the same rules as the migration: a profile is
/// needed first, codes are matched without spaces, unknown codes fail.
class FakeGroupBackend implements GroupBackend, LiveBackend {
  FakeGroupBackend({this.uid = 'me'});

  final String uid;
  bool offline = false;
  int signIns = 0;

  final Map<String, Profile> profiles = {};
  final Map<String, Group> groups = {};
  final Map<String, Set<String>> memberships = {};
  int _next = 0;

  void _check() {
    if (offline) throw GroupException.offline;
  }

  @override
  Future<String> ensureSignedIn() async {
    _check();
    signIns++;
    return uid;
  }

  @override
  Future<void> saveProfile(Profile profile) async {
    _check();
    profiles[uid] = profile;
  }

  void _needProfile() {
    if (!profiles.containsKey(uid)) throw const GroupException('Kies eerst een naam.');
  }

  /// A group someone else made, to join in tests.
  Group addGroup(String code, String name, {String areaId = 'ssz', Map<String, Profile> members = const {}}) {
    final g = Group(id: 'g${_next++}', code: code, name: name, areaId: areaId);
    groups[g.id] = g;
    profiles.addAll(members);
    memberships[g.id] = {...members.keys};
    return g;
  }

  @override
  Future<Group> createGroup({required String name, required String areaId, DateTime? startsOn, DateTime? endsOn}) async {
    _check();
    _needProfile();
    final g = Group(
        id: 'g${_next++}', code: 'K7Q4ZM', name: name, areaId: areaId, startsOn: startsOn, endsOn: endsOn,
        createdBy: uid, createdAt: DateTime.utc(2027, 1, 15, 7));
    groups[g.id] = g;
    memberships[g.id] = {uid};
    return g;
  }

  @override
  Future<Group> joinGroup(String code) async {
    _check();
    _needProfile();
    final g = groups.values.where((g) => g.code == GroupCode.normalize(code)).firstOrNull;
    if (g == null) throw const GroupException('Geen groep gevonden met deze code.');
    memberships[g.id]!.add(uid);
    return g;
  }

  @override
  Future<Group?> fetchGroup(String groupId) async {
    _check();
    return memberships[groupId]?.contains(uid) == true ? groups[groupId] : null;
  }

  @override
  Future<List<GroupMember>> members(String groupId) async {
    _check();
    return [
      for (final id in memberships[groupId] ?? const <String>{})
        GroupMember(userId: id, name: profiles[id]!.name, color: profiles[id]!.color, sharing: true),
    ];
  }

  @override
  Future<void> leaveGroup(String groupId) async {
    _check();
    memberships[groupId]?.remove(uid);
  }

  @override
  Future<Group> closeGroup(String groupId) async {
    _check();
    final g = groups[groupId]!;
    if (g.createdBy != uid) throw const GroupException('Alleen wie de groep maakte kan de vakantie afsluiten.');
    final closed = Group(
        id: g.id, code: g.code, name: g.name, areaId: g.areaId, startsOn: g.startsOn, endsOn: g.endsOn,
        createdBy: g.createdBy, createdAt: g.createdAt, closedAt: DateTime.utc(2027, 1, 22, 17));
    groups[groupId] = closed;
    return closed;
  }

  @override
  Future<List<Group>> myGroups() async {
    _check();
    return [for (final g in groups.values) if (memberships[g.id]?.contains(uid) ?? false) g].reversed.toList();
  }

  List<ReportRow> reportRows = const [];

  @override
  Future<List<ReportRow>> groupReport(String groupId) async {
    _check();
    return reportRows;
  }

  // ── LiveBackend ──

  /// Server-side runs by client id, as the `runs` table would hold them.
  final Map<String, Map<String, dynamic>> runs = {};
  final Map<String, LivePosition> positions = {};
  final Map<String, bool> sharingByGroup = {};
  List<LeaderboardRow> board = const [];
  int calls = 0;

  /// Refuses calls with a server error (not offline).
  String? refuse;

  /// Realtime listeners, to push changes in tests.
  final List<void Function(LivePosition)> listeners = [];
  final List<void Function(String)> removeListeners = [];

  void _live() {
    _check();
    calls++;
    if (refuse != null) throw GroupException(refuse!);
  }

  @override
  Future<void> upsertRuns(List<Map<String, dynamic>> rows) async {
    _live();
    for (final r in rows) {
      runs[r['client_id'] as String] = r;
    }
  }

  @override
  Future<void> deleteRuns(List<String> clientIds) async {
    _live();
    clientIds.forEach(runs.remove);
  }

  @override
  Future<void> setSharing(String groupId, bool sharing) async {
    _live();
    sharingByGroup[groupId] = sharing;
    if (!sharing) positions.remove(uid);
  }

  @override
  Future<void> upsertLivePosition(LivePosition position) async {
    _live();
    positions[position.userId] = position;
  }

  @override
  Future<List<LivePosition>> livePositions(String groupId) async {
    _live();
    return positions.values.where((p) => p.groupId == groupId).toList();
  }

  @override
  Future<Unsubscribe> watchLivePositions(String groupId, void Function(LivePosition) onChange,
      {void Function(String userId)? onRemove}) async {
    _check();
    listeners.add(onChange);
    if (onRemove != null) removeListeners.add(onRemove);
    return () async {
      listeners.remove(onChange);
      if (onRemove != null) removeListeners.remove(onRemove);
    };
  }

  @override
  Future<List<LeaderboardRow>> leaderboard(String groupId, DateTime from, DateTime to) async {
    _live();
    lastBoardRange = (from, to);
    return board;
  }

  (DateTime, DateTime)? lastBoardRange;

  final Map<String, Meetup> serverMeetups = {};
  final List<void Function()> meetupListeners = [];

  @override
  Future<List<Meetup>> meetups(String groupId, DateTime since) async {
    _live();
    return [
      for (final m in serverMeetups.values)
        if (m.groupId == groupId && !m.meetAt.isBefore(since)) m,
    ]..sort((a, b) => a.meetAt.compareTo(b.meetAt));
  }

  @override
  Future<void> upsertMeetup(Meetup meetup) async {
    _live();
    serverMeetups[meetup.id] = meetup;
  }

  @override
  Future<void> deleteMeetup(String id) async {
    _live();
    serverMeetups.remove(id);
  }

  @override
  Future<void> markMeetupSeen(String meetupId) async {
    _live();
    final m = serverMeetups[meetupId];
    if (m == null) throw const GroupException('Afspreekpunt bestaat niet.');
    serverMeetups[meetupId] = m.withSeen(uid);
  }

  @override
  Future<Unsubscribe> watchMeetups(String groupId, void Function() onChange) async {
    _check();
    meetupListeners.add(onChange);
    return () async => meetupListeners.remove(onChange);
  }

  List<PisteRankRow> pisteRows = const [];

  @override
  Future<List<PisteRankRow>> pisteRanking(String groupId, DateTime from, DateTime to) async {
    _live();
    return pisteRows;
  }
}

const leon = Profile(name: 'Leon', color: '#F97316');

/// A loaded controller; with [profile] the welcome screen is skipped.
Future<GroupController> groupController({
  Profile? profile = leon,
  GroupBackend? backend,
  MemorySettingsStore? settings,
}) async {
  final c = GroupController(settings: settings ?? MemorySettingsStore(profile: profile), backend: backend);
  await c.load();
  return c;
}
