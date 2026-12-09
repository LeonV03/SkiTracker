import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';

import '../../data/local/database.dart';
import '../../data/remote/group_models.dart';
import '../../data/remote/live_models.dart';
import 'group_controller.dart';

/// A friend's last known position, from the server or the local cache.
class Friend {
  const Friend({
    required this.userId,
    required this.name,
    required this.color,
    this.lat,
    this.lon,
    this.status,
    this.speedKmh,
    this.recordedAt,
  });

  final String userId;
  final String name;
  final String color;
  final double? lat;
  final double? lon;
  final LiveStatus? status;
  final double? speedKmh;
  final DateTime? recordedAt;

  bool get hasPosition => lat != null && lon != null && recordedAt != null;

  /// Older than this is drawn faded on the map.
  static const staleAfter = Duration(minutes: 10);

  bool isStale(DateTime now) => recordedAt == null || now.difference(recordedAt!) > staleAfter;

  factory Friend.fromRow(FriendRow r) => Friend(
        userId: r.userId,
        name: r.name,
        color: r.color,
        lat: r.lat,
        lon: r.lon,
        status: LiveStatus.parse(r.status),
        speedKmh: r.speedKmh,
        recordedAt: r.recordedAtMs == null ? null : DateTime.fromMillisecondsSinceEpoch(r.recordedAtMs!, isUtc: true),
      );
}

/// "In de lift · nu", "In een hut · 14 min geleden".
String friendStatusLine(Friend f, DateTime now) {
  if (!f.hasPosition || f.status == null) return 'Nog geen positie';
  return '${f.status!.label} · ${agoText(now.difference(f.recordedAt!))}';
}

String agoText(Duration d) {
  if (d.inMinutes < 2) return 'nu';
  if (d.inMinutes < 60) return '${d.inMinutes} min geleden';
  if (d.inHours < 24) return '${d.inHours} uur geleden';
  return '${d.inDays} ${d.inDays == 1 ? 'dag' : 'dagen'} geleden';
}

/// Friends' positions. Realtime is only open while the map is on screen and
/// the app is in the foreground (docs/BATTERIJ.md); otherwise the last known
/// positions come from the local cache.
class FriendsController extends ChangeNotifier {
  FriendsController({required this.db, required this.group, this.backend}) {
    group.addListener(_onGroup);
  }

  final AppDatabase db;
  final GroupController group;
  final LiveBackend? backend;

  Map<String, Friend> _byId = {};
  String? _groupId;
  bool _mapVisible = false;
  bool _foreground = true;
  Unsubscribe? _unsubscribe;
  Future<void>? _connecting;

  /// Everyone in the group except you, with or without a position.
  List<Friend> get friends => _byId.values.where((f) => f.userId != group.userId).toList();

  Friend? byId(String userId) => _byId[userId];

  bool get live => _unsubscribe != null;

  void setMapVisible(bool visible) {
    _mapVisible = visible;
    unawaited(_update());
  }

  void setForeground(bool foreground) {
    _foreground = foreground;
    unawaited(_update());
  }

  void _onGroup() => unawaited(_update());

  Future<void> _update() async {
    final gid = group.group?.id;
    if (gid != _groupId) {
      await _disconnect();
      _groupId = gid;
      _byId = {};
      if (gid != null) await _loadCache(gid);
      notifyListeners();
    }
    await _mergeMembers();
    final want = gid != null && _mapVisible && _foreground && backend != null;
    if (want && _unsubscribe == null) {
      await (_connecting ??= _connect(gid).whenComplete(() => _connecting = null));
    } else if (!want) {
      await _disconnect();
    }
  }

  Future<void> _loadCache(String groupId) async {
    for (final r in await db.friendsOf(groupId)) {
      _byId[r.userId] = Friend.fromRow(r);
    }
  }

  /// Names and colors from the member list; people who left are dropped.
  Future<void> _mergeMembers() async {
    final gid = _groupId;
    final members = group.members;
    if (gid == null || members.isEmpty) return;
    var changed = false;
    for (final m in members) {
      final old = _byId[m.userId];
      if (old != null && old.name == m.name && old.color == m.color) continue;
      final f = Friend(
        userId: m.userId,
        name: m.name,
        color: m.color,
        lat: old?.lat,
        lon: old?.lon,
        status: old?.status,
        speedKmh: old?.speedKmh,
        recordedAt: old?.recordedAt,
      );
      _byId[m.userId] = f;
      await _save(gid, f);
      changed = true;
    }
    final ids = {for (final m in members) m.userId};
    if (_byId.keys.any((id) => !ids.contains(id))) {
      _byId.removeWhere((id, _) => !ids.contains(id));
      await db.keepFriends(gid, ids);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Fetches all positions once, then listens for changes.
  Future<void> _connect(String groupId) async {
    try {
      await _applyAll(await backend!.livePositions(groupId));
      if (_groupId != groupId || !_mapVisible || !_foreground) return;
      _unsubscribe = await backend!.watchLivePositions(
        groupId,
        (p) => unawaited(_apply(p)),
        onRemove: (userId) => unawaited(_clearPosition(userId)),
      );
    } on GroupException {
      // Offline: the cached positions stay on the map. Tried again on the next open.
    }
  }

  Future<void> _disconnect() async {
    final u = _unsubscribe;
    _unsubscribe = null;
    if (u != null) await u();
  }

  /// Pull to refresh on the group screen: one fetch, no Realtime.
  Future<void> refresh() async {
    // Right after joining, the group listener may not have run yet.
    if (_groupId != group.group?.id) await _update();
    final gid = _groupId;
    if (gid == null || backend == null) return;
    try {
      await _applyAll(await backend!.livePositions(gid));
    } on GroupException {
      // Keep what we have.
    }
  }

  /// A full fetch: who is missing has paused sharing or left.
  Future<void> _applyAll(List<LivePosition> positions) async {
    for (final p in positions) {
      await _apply(p, notify: false);
    }
    final seen = {for (final p in positions) p.userId};
    for (final f in _byId.values.toList()) {
      if (f.hasPosition && !seen.contains(f.userId)) await _clearPosition(f.userId, notify: false);
    }
    notifyListeners();
  }

  Future<void> _clearPosition(String userId, {bool notify = true}) async {
    final gid = _groupId;
    final old = _byId[userId];
    if (gid == null || old == null) return;
    final f = Friend(userId: old.userId, name: old.name, color: old.color);
    _byId[userId] = f;
    await _save(gid, f);
    if (notify) notifyListeners();
  }

  Future<void> _apply(LivePosition p, {bool notify = true}) async {
    final gid = _groupId;
    if (gid == null || p.groupId != gid) return;
    final old = _byId[p.userId];
    // Realtime can deliver out of order; keep the newest.
    if (old?.recordedAt != null && old!.recordedAt!.isAfter(p.recordedAt)) return;
    final f = Friend(
      userId: p.userId,
      name: old?.name ?? '?',
      color: old?.color ?? profileColors.first.$1,
      lat: p.lat,
      lon: p.lon,
      status: p.status,
      speedKmh: p.speedKmh,
      recordedAt: p.recordedAt,
    );
    _byId[p.userId] = f;
    await _save(gid, f);
    if (notify) notifyListeners();
  }

  Future<void> _save(String groupId, Friend f) => db.saveFriend(FriendsCacheCompanion.insert(
        userId: f.userId,
        groupId: groupId,
        name: f.name,
        color: f.color,
        lat: Value(f.lat),
        lon: Value(f.lon),
        status: Value(f.status?.name),
        speedKmh: Value(f.speedKmh),
        recordedAtMs: Value(f.recordedAt?.millisecondsSinceEpoch),
      ));

  @override
  void dispose() {
    group.removeListener(_onGroup);
    unawaited(_disconnect());
    super.dispose();
  }
}
