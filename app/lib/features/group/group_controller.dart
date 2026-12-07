import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/local/settings_store.dart';
import '../../data/remote/group_backend.dart';
import '../../data/remote/group_models.dart';

/// Profile and active group. Local first: everything works without a
/// connection except creating, joining and leaving a group.
class GroupController extends ChangeNotifier {
  GroupController({required this.settings, this.backend, this.inviteUrl});

  final SettingsStore settings;

  /// Null when this build has no Supabase configured.
  final GroupBackend? backend;

  /// Download page for the invite text (phase 5); may be null.
  final String? inviteUrl;

  Profile? profile;
  Group? group;
  List<GroupMember> members = const [];

  /// Anonymous user id, known after the first successful sign-in.
  String? userId;

  /// Location sharing; changing it works offline (sent via the outbox).
  bool sharing = true;

  /// Set by main: sends the sharing switch when there is a connection.
  Future<void> Function(String groupId, bool sharing)? onSharingChanged;

  bool loaded = false;
  bool busy = false;
  String? error;

  bool get hasBackend => backend != null;

  /// Only who made the group may close the vacation.
  bool get isOwner => group?.createdBy != null && group!.createdBy == userId;

  bool get isClosed => group?.isClosed ?? false;
  bool get needsProfile => loaded && profile == null;

  Future<void> load() async {
    profile = await settings.readProfile();
    group = await settings.readGroup();
    sharing = await settings.readSharing();
    loaded = true;
    notifyListeners();
  }

  /// Background sync when the app starts or comes online. Never throws.
  Future<void> sync() async {
    if (backend == null || profile == null) return;
    try {
      await _ensureProfileOnServer();
      final g = group;
      if (g != null) {
        final fresh = await backend!.fetchGroup(g.id);
        if (fresh == null) {
          // Removed from the group (or it was deleted) while we were away.
          await _setGroup(null);
        } else {
          await _setGroup(fresh);
          members = await backend!.members(fresh.id);
          await _claimColor();
        }
        notifyListeners();
      }
    } on GroupException {
      // Offline: try again later.
    }
  }

  Future<void> saveProfile(Profile p) async {
    profile = p;
    await settings.writeProfile(p);
    await settings.writeProfileSynced(false);
    notifyListeners();
    await sync();
  }

  Future<bool> create({required String name, required String areaId, DateTime? startsOn, DateTime? endsOn}) =>
      _run(() async {
        final g = await _withProfile(
            () => backend!.createGroup(name: name.trim(), areaId: areaId, startsOn: startsOn, endsOn: endsOn));
        await _setGroup(g);
        members = await backend!.members(g.id);
        await _claimColor();
      });

  Future<bool> join(String code) => _run(() async {
        if (!GroupCode.isValid(code)) {
          throw const GroupException('Een groepscode heeft 6 tekens, bijvoorbeeld K7Q 4ZM.');
        }
        final g = await _withProfile(() => backend!.joinGroup(GroupCode.normalize(code)));
        await _setGroup(g);
        members = await backend!.members(g.id);
        await _claimColor();
      });

  /// Takes a color nobody who joined earlier has (see [assignColor]) and
  /// sends it. You never pick a color yourself.
  Future<void> _claimColor() async {
    final p = profile, me = userId;
    if (p == null || me == null) return;
    final color = assignColor(members, me, p.color);
    if (color == p.color) return;
    final updated = Profile(name: p.name, color: color);
    profile = updated;
    await settings.writeProfile(updated);
    await settings.writeProfileSynced(false);
    members = [
      for (final m in members)
        m.userId == me ? GroupMember(userId: m.userId, name: m.name, color: color, sharing: m.sharing) : m,
    ];
    await _ensureProfileOnServer();
  }

  /// Runs [call] with the profile on the server. When the server lost the
  /// profile although the phone thinks it was sent, send it again and retry once.
  Future<T> _withProfile<T>(Future<T> Function() call) async {
    await _ensureProfileOnServer();
    try {
      return await call();
    } on GroupException catch (e) {
      if (e.message != GroupException.noProfile.message) rethrow;
      await settings.writeProfileSynced(false);
      await _ensureProfileOnServer();
      return call();
    }
  }

  Future<bool> leave() => _run(() async {
        final g = group;
        if (g == null) return;
        await backend!.leaveGroup(g.id);
        await _setGroup(null);
      });

  /// "Vakantie afsluiten": read-only for everyone, report in the history.
  Future<bool> closeGroup() => _run(() async {
        final g = group;
        if (g == null) return;
        final closed = await backend!.closeGroup(g.id);
        await _setGroup(closed);
        await _rememberInHistory(closed);
      });

  /// After a closed vacation: free the group tab for a new group. Membership
  /// stays on the server, so the old group stays in the history.
  Future<void> startNew() async {
    final g = group;
    if (g != null) await _rememberInHistory(g);
    await _setGroup(null);
    notifyListeners();
  }

  static const _historyKey = 'groups';
  static const _hiddenKey = 'hidden_groups';

  /// Removes a group from my history on this phone only: for the others the
  /// group and its report stay. An open (not closed) group cannot be removed.
  Future<bool> removeFromHistory(Group g) async {
    if (g.id == group?.id && !g.isClosed) return false;
    final hidden = await _hidden()..add(g.id);
    await settings.writeCache(_hiddenKey, jsonEncode(hidden.toList()));
    if (g.id == group?.id) await startNew();
    return true;
  }

  Future<Set<String>> _hidden() async {
    final raw = await settings.readCache(_hiddenKey);
    if (raw == null) return {};
    try {
      return {for (final x in jsonDecode(raw) as List) x as String};
    } catch (_) {
      return {};
    }
  }

  /// My groups, newest first. From the server when there is signal, else the
  /// last list kept on the phone.
  Future<List<Group>> history() async {
    final hidden = await _hidden();
    return [for (final g in await _history()) if (!hidden.contains(g.id)) g];
  }

  Future<List<Group>> _history() async {
    final b = backend;
    if (b != null && profile != null) {
      try {
        userId ??= await b.ensureSignedIn();
        final list = await b.myGroups();
        await settings.writeCache(_historyKey, jsonEncode([for (final g in list) g.toJson()]));
        return list;
      } on GroupException {
        // Offline: the kept list.
      }
    }
    return _cachedHistory();
  }

  Future<List<Group>> _cachedHistory() async {
    final raw = await settings.readCache(_historyKey);
    if (raw == null) return [?group];
    try {
      return [for (final j in jsonDecode(raw) as List) Group.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return [?group];
    }
  }

  Future<void> _rememberInHistory(Group g) async {
    final list = await _cachedHistory();
    final merged = [g, for (final x in list) if (x.id != g.id) x];
    await settings.writeCache(_historyKey, jsonEncode([for (final x in merged) x.toJson()]));
  }

  /// The vacation report rows; kept on the phone per group for offline.
  Future<List<ReportRow>?> report(String groupId) async {
    final key = 'report_$groupId';
    final b = backend;
    if (b != null) {
      try {
        final rows = await b.groupReport(groupId);
        await settings.writeCache(key, jsonEncode([for (final r in rows) r.toJson()]));
        return rows;
      } on GroupException {
        // Offline: below.
      }
    }
    final raw = await settings.readCache(key);
    if (raw == null) return null;
    try {
      return [for (final j in jsonDecode(raw) as List) ReportRow.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return null;
    }
  }

  Future<void> setSharing(bool on) async {
    if (on == sharing) return;
    sharing = on;
    await settings.writeSharing(on);
    notifyListeners();
    final g = group;
    if (g != null) await onSharingChanged?.call(g.id, on);
  }

  void clearError() {
    error = null;
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (busy) return false;
    if (backend == null) {
      error = GroupException.notConfigured.message;
      notifyListeners();
      return false;
    }
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on GroupException catch (e) {
      error = e.message;
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _ensureProfileOnServer() async {
    final p = profile;
    if (p == null) throw GroupException.noProfile;
    userId = await backend!.ensureSignedIn();
    if (await settings.readProfileSynced()) return;
    await backend!.saveProfile(p);
    // Saving may have replaced a lost account with a fresh one.
    userId = await backend!.ensureSignedIn();
    // Only mark synced if nothing changed meanwhile.
    if (profile == p) await settings.writeProfileSynced(true);
  }

  Future<void> _setGroup(Group? g) async {
    // A new group starts with sharing on, as on the server.
    if (g != null && g.id != group?.id && !sharing) {
      sharing = true;
      await settings.writeSharing(true);
    }
    group = g;
    if (g == null) members = const [];
    await settings.writeGroup(g);
  }
}
