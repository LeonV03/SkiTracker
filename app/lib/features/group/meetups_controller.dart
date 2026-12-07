import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../data/local/settings_store.dart';
import '../../data/remote/group_models.dart';
import '../../data/remote/live_models.dart';
import '../../data/remote/outbox_sync.dart';
import 'group_controller.dart';

/// Meetups of the active group. Made and removed on the phone first (works
/// without signal), sent through the outbox. Like the friends' positions,
/// Realtime is only open while the map is on screen in the foreground.
class MeetupsController extends ChangeNotifier {
  MeetupsController({
    required this.group,
    required this.settings,
    required this.outbox,
    this.backend,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    group.addListener(_onGroup);
    outbox.onSent = () => unawaited(refresh());
    // The group may already be loaded: pick it up now, not only on a change.
    _onGroup();
  }

  final GroupController group;
  final SettingsStore settings;
  final OutboxSync outbox;
  final LiveBackend? backend;
  final DateTime Function() _now;

  List<Meetup> _all = const [];
  String? _groupId;
  bool _mapVisible = false;
  bool _foreground = true;
  Unsubscribe? _unsubscribe;
  Future<void>? _connecting;

  /// Upcoming (and up to an hour ago), soonest first.
  List<Meetup> get meetups {
    final now = _now();
    return [for (final m in _all) if (m.isCurrent(now)) m]..sort((a, b) => a.meetAt.compareTo(b.meetAt));
  }

  /// The next one to show on the map and the group screen.
  Meetup? get next => meetups.firstOrNull;

  bool get canCreate => group.group != null && !group.isClosed;

  void setMapVisible(bool visible) {
    _mapVisible = visible;
    unawaited(_update());
  }

  void setForeground(bool foreground) {
    final back = foreground && !_foreground;
    _foreground = foreground;
    unawaited(_update());
    // Back in the app: fetch once, so a new meetup asks for "Gezien" right away.
    if (back) unawaited(refresh());
  }

  /// Meetups of others that I have not confirmed yet, soonest first. The app
  /// shows the first one as a banner that stays until I tap "Gezien".
  List<Meetup> get unseen {
    final me = group.userId;
    if (me == null) return const [];
    return [for (final m in meetups) if (m.createdBy != null && !m.seenByUser(me)) m];
  }

  /// The group's members with ✓ (seen) or not, in order of joining.
  List<({GroupMember member, bool seen})> seenList(Meetup m) => [
        for (final member in group.members) (member: member, seen: m.seenByUser(member.userId)),
      ];

  /// "Gezien": visible at once, sent when there is signal.
  Future<void> markSeen(String id) async {
    final gid = _groupId;
    final me = group.userId;
    if (gid == null || me == null) return;
    _all = [for (final m in _all) m.id == id ? m.withSeen(me) : m];
    await _saveCache(gid);
    notifyListeners();
    await outbox.queueMeetupSeen(id);
    unawaited(outbox.flush(force: true));
  }

  void _onGroup() => unawaited(_update());

  Future<void> _update() async {
    final gid = group.group?.id;
    if (gid != _groupId) {
      await _disconnect();
      _groupId = gid;
      _all = gid == null ? const [] : await _loadCache(gid);
      notifyListeners();
      if (gid != null) unawaited(refresh());
    }
    final want = gid != null && _mapVisible && _foreground && backend != null;
    if (want && _unsubscribe == null) {
      await (_connecting ??= _connect(gid).whenComplete(() => _connecting = null));
    } else if (!want) {
      await _disconnect();
    }
  }

  Future<void> _connect(String groupId) async {
    try {
      await refresh();
      if (_groupId != groupId || !_mapVisible || !_foreground) return;
      _unsubscribe = await backend!.watchMeetups(groupId, () => unawaited(refresh()));
    } on GroupException {
      // Offline: the cached meetups stay. Tried again on the next open.
    }
  }

  Future<void> _disconnect() async {
    final u = _unsubscribe;
    _unsubscribe = null;
    if (u != null) await u();
  }

  /// Fetches the server list and keeps what still waits in the outbox.
  Future<void> refresh() async {
    final gid = _groupId;
    final b = backend;
    if (gid == null || b == null) return;
    try {
      final server = await b.meetups(gid, _now().subtract(const Duration(hours: 1)));
      if (_groupId != gid) return;
      final pending = await outbox.pendingMeetups();
      final local = {for (final m in _all) m.id: m};
      final me = group.userId;
      _all = [
        for (final m in server)
          if (!pending.deletes.contains(m.id))
            // My "Gezien" may still be waiting in the outbox: keep it.
            me != null && (pending.seen.contains(m.id) || (local[m.id]?.seenBy.contains(me) ?? false))
                ? m.withSeen(me)
                : m,
        for (final id in pending.upserts)
          if (local[id] != null && !server.any((m) => m.id == id)) local[id]!,
      ];
      await _saveCache(gid);
      notifyListeners();
    } on GroupException {
      // Keep what we have.
    }
  }

  /// Plans a meetup; visible right away, sent when there is signal.
  Future<Meetup?> create({
    required double lat,
    required double lon,
    required String place,
    required DateTime meetAt,
    String? note,
  }) async {
    final gid = group.group?.id;
    if (gid == null) return null;
    final m = Meetup(
      id: const Uuid().v4(),
      groupId: gid,
      lat: lat,
      lon: lon,
      place: place.trim().isEmpty ? 'Afspreekpunt' : _cut(place.trim(), 60),
      meetAt: meetAt.toUtc(),
      note: note == null || note.trim().isEmpty ? null : _cut(note.trim(), 120),
      createdBy: group.userId,
    );
    _all = [..._all, m];
    await _saveCache(gid);
    notifyListeners();
    await outbox.queueMeetup(m);
    unawaited(outbox.flush(force: true));
    return m;
  }

  Future<void> remove(String id) async {
    final gid = _groupId;
    if (gid == null) return;
    _all = [for (final m in _all) if (m.id != id) m];
    await _saveCache(gid);
    notifyListeners();
    await outbox.queueMeetupDelete(id);
    unawaited(outbox.flush(force: true));
  }

  static String _cut(String s, int max) => s.length <= max ? s : s.substring(0, max);

  Future<List<Meetup>> _loadCache(String gid) async {
    final raw = await settings.readMeetups(gid);
    if (raw == null) return const [];
    try {
      return [for (final j in jsonDecode(raw) as List) ?Meetup.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveCache(String gid) =>
      settings.writeMeetups(gid, jsonEncode([for (final m in _all) m.toJson()]));

  @override
  void dispose() {
    group.removeListener(_onGroup);
    outbox.onSent = null;
    unawaited(_disconnect());
    super.dispose();
  }
}

/// "Vandaag 12:30", "Morgen 9:00", "di 14:00".
String meetupWhen(DateTime at, DateTime now) {
  final l = at.toLocal(), n = now.toLocal();
  final day = DateTime(l.year, l.month, l.day);
  final today = DateTime(n.year, n.month, n.day);
  final diff = day.difference(today).inDays;
  final time = '${l.hour}:${l.minute.toString().padLeft(2, '0')}';
  if (diff == 0) return 'Vandaag $time';
  if (diff == 1) return 'Morgen $time';
  if (diff == -1) return 'Gisteren $time';
  const days = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];
  return '${days[l.weekday - 1]} ${l.day}-${l.month} $time';
}
