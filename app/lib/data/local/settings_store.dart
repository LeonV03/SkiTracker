import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../remote/group_models.dart';

/// Small key-value settings on the phone: profile and active group.
/// The phone is the source of truth; the server copy follows when online.
abstract interface class SettingsStore {
  Future<Profile?> readProfile();
  Future<void> writeProfile(Profile profile);

  /// Whether the current profile has reached the server.
  Future<bool> readProfileSynced();
  Future<void> writeProfileSynced(bool synced);

  Future<Group?> readGroup();
  Future<void> writeGroup(Group? group);

  /// Location sharing with the group; on by default.
  Future<bool> readSharing();
  Future<void> writeSharing(bool sharing);

  /// Last leaderboard per period, shown when offline. Raw JSON.
  Future<String?> readLeaderboard(String key);
  Future<void> writeLeaderboard(String key, String json);

  /// Meetups of a group as last seen (and made offline), raw JSON list.
  Future<String?> readMeetups(String groupId);
  Future<void> writeMeetups(String groupId, String json);

  /// My groups and vacation reports, kept for offline (JSON).
  Future<String?> readCache(String key);
  Future<void> writeCache(String key, String json);
}

class PrefsSettingsStore implements SettingsStore {
  PrefsSettingsStore([SharedPreferencesAsync? prefs]) : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  static const _profileKey = 'profile';
  static const _profileSyncedKey = 'profile_synced';
  static const _groupKey = 'active_group';

  @override
  Future<Profile?> readProfile() async => _decode(await _prefs.getString(_profileKey), Profile.fromJson);

  @override
  Future<void> writeProfile(Profile profile) => _prefs.setString(_profileKey, jsonEncode(profile.toJson()));

  @override
  Future<bool> readProfileSynced() async => await _prefs.getBool(_profileSyncedKey) ?? false;

  @override
  Future<void> writeProfileSynced(bool synced) => _prefs.setBool(_profileSyncedKey, synced);

  @override
  Future<Group?> readGroup() async => _decode(await _prefs.getString(_groupKey), Group.fromJson);

  @override
  Future<void> writeGroup(Group? group) =>
      group == null ? _prefs.remove(_groupKey) : _prefs.setString(_groupKey, jsonEncode(group.toJson()));

  @override
  Future<bool> readSharing() async => await _prefs.getBool(_sharingKey) ?? true;

  @override
  Future<void> writeSharing(bool sharing) => _prefs.setBool(_sharingKey, sharing);

  @override
  Future<String?> readLeaderboard(String key) => _prefs.getString('leaderboard_$key');

  @override
  Future<void> writeLeaderboard(String key, String json) => _prefs.setString('leaderboard_$key', json);

  @override
  Future<String?> readMeetups(String groupId) => _prefs.getString('meetups_$groupId');

  @override
  Future<void> writeMeetups(String groupId, String json) => _prefs.setString('meetups_$groupId', json);

  @override
  Future<String?> readCache(String key) => _prefs.getString('cache_$key');

  @override
  Future<void> writeCache(String key, String json) => _prefs.setString('cache_$key', json);

  static const _sharingKey = 'sharing';

  static T? _decode<T>(String? raw, T Function(Map<String, dynamic>) fromJson) {
    if (raw == null) return null;
    try {
      return fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null; // Unreadable after an app update: start fresh.
    }
  }
}

/// For tests and for platforms without storage.
class MemorySettingsStore implements SettingsStore {
  MemorySettingsStore({this.profile, this.group, this.profileSynced = false});

  Profile? profile;
  Group? group;
  bool profileSynced;

  @override
  Future<Profile?> readProfile() async => profile;

  @override
  Future<void> writeProfile(Profile profile) async => this.profile = profile;

  @override
  Future<bool> readProfileSynced() async => profileSynced;

  @override
  Future<void> writeProfileSynced(bool synced) async => profileSynced = synced;

  @override
  Future<Group?> readGroup() async => group;

  @override
  Future<void> writeGroup(Group? group) async => this.group = group;

  bool sharing = true;
  final Map<String, String> leaderboards = {};

  @override
  Future<bool> readSharing() async => sharing;

  @override
  Future<void> writeSharing(bool sharing) async => this.sharing = sharing;

  @override
  Future<String?> readLeaderboard(String key) async => leaderboards[key];

  @override
  Future<void> writeLeaderboard(String key, String json) async => leaderboards[key] = json;

  final Map<String, String> meetups = {};

  @override
  Future<String?> readMeetups(String groupId) async => meetups[groupId];

  @override
  Future<void> writeMeetups(String groupId, String json) async => meetups[groupId] = json;

  final Map<String, String> cache = {};

  @override
  Future<String?> readCache(String key) async => cache[key];

  @override
  Future<void> writeCache(String key, String json) async => cache[key] = json;
}
