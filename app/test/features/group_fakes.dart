import 'package:skitracker/data/local/settings_store.dart';
import 'package:skitracker/data/remote/group_backend.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/features/group/group_controller.dart';

/// In-memory server with the same rules as the migration: a profile is
/// needed first, codes are matched without spaces, unknown codes fail.
class FakeGroupBackend implements GroupBackend {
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
    final g = Group(id: 'g${_next++}', code: 'K7Q4ZM', name: name, areaId: areaId, startsOn: startsOn, endsOn: endsOn);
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
}

const leon = Profile(name: 'Leon', color: '#7DD3FC');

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
