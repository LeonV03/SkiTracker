import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'group_backend.dart';
import 'group_models.dart';

/// [GroupBackend] on Supabase: anonymous sign-in, RLS-protected tables and
/// the `create_group` / `join_group` functions from supabase/migrations.
class SupabaseGroupBackend implements GroupBackend {
  SupabaseGroupBackend(this._client);

  final SupabaseClient _client;

  static const _timeout = Duration(seconds: 15);

  /// Starts the client once. The session is kept on the phone by supabase_flutter.
  static Future<SupabaseGroupBackend> initialize({required String url, required String publishableKey}) async {
    final supabase = await Supabase.initialize(url: url, publishableKey: publishableKey);
    return SupabaseGroupBackend(supabase.client);
  }

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const GroupException('Nog niet aangemeld. Probeer het opnieuw.');
    return id;
  }

  @override
  Future<String> ensureSignedIn() => _guard(() async {
        final user = _client.auth.currentUser;
        if (user != null) return user.id;
        final res = await _client.auth.signInAnonymously();
        return res.user!.id;
      });

  @override
  Future<void> saveProfile(Profile profile) => _guard(() async {
        await _client.from('profiles').upsert({'id': _uid, ...profile.toJson()});
      });

  @override
  Future<Group> createGroup({
    required String name,
    required String areaId,
    DateTime? startsOn,
    DateTime? endsOn,
  }) =>
      _guard(() async {
        final draft = Group(id: '', code: '', name: name, areaId: areaId, startsOn: startsOn, endsOn: endsOn).toJson();
        final row = await _client.rpc('create_group', params: {
          'p_name': name,
          'p_area_id': areaId,
          'p_starts_on': draft['starts_on'],
          'p_ends_on': draft['ends_on'],
        });
        return Group.fromJson(_single(row));
      });

  @override
  Future<Group> joinGroup(String code) => _guard(() async {
        final row = await _client.rpc('join_group', params: {'p_code': code});
        return Group.fromJson(_single(row));
      });

  @override
  Future<Group?> fetchGroup(String groupId) => _guard(() async {
        final row = await _client.from('groups').select().eq('id', groupId).maybeSingle();
        return row == null ? null : Group.fromJson(row);
      });

  @override
  Future<List<GroupMember>> members(String groupId) => _guard(() async {
        final rows = await _client
            .from('group_members')
            .select('user_id, sharing, joined_at, profiles(name, color)')
            .eq('group_id', groupId)
            .order('joined_at');
        return [
          for (final r in rows)
            GroupMember(
              userId: r['user_id'] as String,
              name: (r['profiles'] as Map?)?['name'] as String? ?? '?',
              color: (r['profiles'] as Map?)?['color'] as String? ?? '#7DD3FC',
              sharing: r['sharing'] as bool? ?? true,
            ),
        ];
      });

  @override
  Future<void> leaveGroup(String groupId) => _guard(() async {
        await _client.from('live_positions').delete().eq('user_id', _uid);
        await _client.from('group_members').delete().eq('group_id', groupId).eq('user_id', _uid);
      });

  static Map<String, dynamic> _single(Object? row) => switch (row) {
        final Map<String, dynamic> m => m,
        [final Map<String, dynamic> m, ...] => m,
        _ => throw const GroupException('Onverwacht antwoord van de server.'),
      };

  /// Turns every failure into a [GroupException] with a Dutch message.
  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call().timeout(_timeout);
    } on GroupException {
      rethrow;
    } on PostgrestException catch (e) {
      throw GroupException(_postgresMessage(e.message));
    } on AuthException catch (e) {
      if (e.statusCode == null) throw GroupException.offline;
      throw const GroupException('Aanmelden lukt niet. Probeer het later opnieuw.');
    } on TimeoutException {
      throw GroupException.offline;
    } catch (_) {
      // SocketException, ClientException, ...: no usable connection.
      throw GroupException.offline;
    }
  }

  static String _postgresMessage(String message) {
    if (message.contains('groep niet gevonden')) return 'Geen groep gevonden met deze code.';
    if (message.contains('maak eerst een profiel aan')) return 'Kies eerst een naam.';
    if (message.contains('niet ingelogd')) return 'Nog niet aangemeld. Probeer het opnieuw.';
    return 'Er ging iets mis op de server. Probeer het opnieuw.';
  }
}
