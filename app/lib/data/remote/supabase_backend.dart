import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'group_backend.dart';
import 'group_models.dart';
import 'live_models.dart';

/// [GroupBackend] on Supabase: anonymous sign-in, RLS-protected tables and
/// the `create_group` / `join_group` functions from supabase/migrations.
class SupabaseGroupBackend implements GroupBackend, LiveBackend {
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
        try {
          await _client.from('profiles').upsert({'id': _uid, ...profile.toJson()});
        } on PostgrestException catch (e) {
          // 23503: the account behind the stored session no longer exists on
          // the server (database reset, account removed). Start a fresh one.
          if (e.code != '23503') rethrow;
          await _client.auth.signOut(scope: SignOutScope.local);
          await _client.auth.signInAnonymously();
          await _client.from('profiles').upsert({'id': _uid, ...profile.toJson()});
        }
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
              color: (r['profiles'] as Map?)?['color'] as String? ?? profileColors.first.$1,
              sharing: r['sharing'] as bool? ?? true,
            ),
        ];
      });

  @override
  Future<void> leaveGroup(String groupId) => _guard(() async {
        await _client.from('live_positions').delete().eq('user_id', _uid);
        await _client.from('group_members').delete().eq('group_id', groupId).eq('user_id', _uid);
      });

  @override
  Future<Group> closeGroup(String groupId) => _guard(() async {
        final row = await _client.rpc('close_group', params: {'p_group': groupId});
        return Group.fromJson(_single(row));
      });

  @override
  Future<List<Group>> myGroups() => _guard(() async {
        // RLS: only groups I am a member of.
        final rows = await _client.from('groups').select().order('created_at', ascending: false);
        return [for (final r in rows) Group.fromJson(r)];
      });

  @override
  Future<List<ReportRow>> groupReport(String groupId) => _guard(() async {
        final rows = await _client.rpc('group_report', params: {'p_group': groupId});
        return [for (final r in rows as List) ReportRow.fromJson(r as Map<String, dynamic>)];
      });

  // ── LiveBackend ────────────────────────────────────────────

  @override
  Future<void> upsertRuns(List<Map<String, dynamic>> runs) => _guard(() async {
        if (runs.isEmpty) return;
        await _client.from('runs').upsert(
          [for (final r in runs) {...r, 'user_id': _uid}],
          onConflict: 'user_id,client_id',
        );
      });

  @override
  Future<void> deleteRuns(List<String> clientIds) => _guard(() async {
        if (clientIds.isEmpty) return;
        await _client.from('runs').delete().eq('user_id', _uid).inFilter('client_id', clientIds);
      });

  @override
  Future<void> setSharing(String groupId, bool sharing) => _guard(() async {
        await _client
            .from('group_members')
            .update({'sharing': sharing})
            .eq('group_id', groupId)
            .eq('user_id', _uid);
        // Paused: friends should not keep seeing where you were.
        if (!sharing) await _client.from('live_positions').delete().eq('user_id', _uid);
      });

  @override
  Future<void> upsertLivePosition(LivePosition position) => _guard(() async {
        await _client.from('live_positions').upsert({...position.toJson(), 'updated_at': DateTime.now().toUtc().toIso8601String()});
      });

  @override
  Future<List<LivePosition>> livePositions(String groupId) => _guard(() async {
        final rows = await _client.from('live_positions').select().eq('group_id', groupId);
        return [for (final r in rows) ?LivePosition.fromJson(r)];
      });

  @override
  Future<Unsubscribe> watchLivePositions(
    String groupId,
    void Function(LivePosition) onChange, {
    void Function(String userId)? onRemove,
  }) async {
    final channel = _client
        .channel('live-$groupId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'live_positions',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'group_id', value: groupId),
          callback: (payload) => _onLive(payload, onChange),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'live_positions',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'group_id', value: groupId),
          callback: (payload) => _onLive(payload, onChange),
        )
        // Delete events cannot be filtered and carry only the primary key
        // (an anonymous user id). The caller ignores ids it does not know.
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'live_positions',
          callback: (payload) {
            final id = payload.oldRecord['user_id'];
            if (id is String) onRemove?.call(id);
          },
        )
        .subscribe();
    return () async {
      await _client.removeChannel(channel);
    };
  }

  static void _onLive(PostgresChangePayload payload, void Function(LivePosition) onChange) {
    final p = LivePosition.fromJson(payload.newRecord);
    if (p != null) onChange(p);
  }

  @override
  Future<List<LeaderboardRow>> leaderboard(String groupId, DateTime from, DateTime to) => _guard(() async {
        final rows = await _client.rpc('leaderboard', params: {
          'p_group': groupId,
          'p_from': from.toUtc().toIso8601String(),
          'p_to': to.toUtc().toIso8601String(),
        });
        return [for (final r in rows as List) LeaderboardRow.fromJson(r as Map<String, dynamic>)];
      });

  @override
  Future<List<PisteRankRow>> pisteRanking(String groupId, DateTime from, DateTime to) => _guard(() async {
        final rows = await _client.rpc('piste_ranking', params: {
          'p_group': groupId,
          'p_from': from.toUtc().toIso8601String(),
          'p_to': to.toUtc().toIso8601String(),
        });
        return [for (final r in rows as List) PisteRankRow.fromJson(r as Map<String, dynamic>)];
      });

  @override
  Future<List<Meetup>> meetups(String groupId, DateTime since) => _guard(() async {
        final rows = await _client
            .from('meetups')
            .select('*, meetup_seen(user_id)')
            .eq('group_id', groupId)
            .gte('meet_at', since.toUtc().toIso8601String())
            .order('meet_at');
        return [for (final r in rows) ?Meetup.fromJson(r)];
      });

  @override
  Future<void> upsertMeetup(Meetup meetup) => _guard(() async {
        await _client.from('meetups').upsert({...meetup.toRow(), 'created_by': _uid});
      });

  @override
  Future<void> markMeetupSeen(String meetupId) => _guard(() async {
        await _client
            .from('meetup_seen')
            .upsert({'meetup_id': meetupId, 'user_id': _uid}, ignoreDuplicates: true);
      });

  @override
  Future<void> deleteMeetup(String id) => _guard(() async {
        await _client.from('meetups').delete().eq('id', id);
      });

  @override
  Future<Unsubscribe> watchMeetups(String groupId, void Function() onChange) async {
    final filter = PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'group_id', value: groupId);
    final channel = _client
        .channel('meetups-$groupId')
        .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'meetups',
            filter: filter,
            callback: (_) => onChange())
        .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'meetups',
            filter: filter,
            callback: (_) => onChange())
        // Deletes cannot be filtered; the caller fetches again, which is cheap.
        .onPostgresChanges(
            event: PostgresChangeEvent.delete, schema: 'public', table: 'meetups', callback: (_) => onChange())
        // "Gezien" from a member; RLS only lets rows of my groups through.
        .onPostgresChanges(
            event: PostgresChangeEvent.insert, schema: 'public', table: 'meetup_seen', callback: (_) => onChange())
        .subscribe();
    return () async {
      await _client.removeChannel(channel);
    };
  }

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
    if (message.contains('groep is afgesloten')) return 'Deze vakantie is al afgesloten. Vraag om een nieuwe code.';
    if (message.contains('alleen de maker')) return 'Alleen wie de groep maakte kan de vakantie afsluiten.';
    if (message.contains('maak eerst een profiel aan')) return GroupException.noProfile.message;
    if (message.contains('niet ingelogd')) return 'Nog niet aangemeld. Probeer het opnieuw.';
    return 'Er ging iets mis op de server. Probeer het opnieuw.';
  }
}
