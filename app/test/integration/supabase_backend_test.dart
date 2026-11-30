// Runs against a real Supabase (local `supabase start`). Skipped unless set:
//   $env:SUPABASE_TEST_URL = "http://127.0.0.1:54321"
//   $env:SUPABASE_TEST_KEY = "<publishable key from supabase status>"
//   flutter test test/integration
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/data/remote/supabase_backend.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _url = Platform.environment['SUPABASE_TEST_URL'];
final _key = Platform.environment['SUPABASE_TEST_KEY'];

/// One phone: its own client and its own anonymous user.
SupabaseGroupBackend phone() => SupabaseGroupBackend(SupabaseClient(
      _url!,
      _key!,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    ));

void main() {
  final skip = _url == null || _key == null ? 'SUPABASE_TEST_URL / SUPABASE_TEST_KEY not set' : null;

  test('two anonymous phones: create, join, members, RLS, leave', () async {
    final a = phone(), b = phone(), outsider = phone();
    final idA = await a.ensureSignedIn();
    final idB = await b.ensureSignedIn();
    await outsider.ensureSignedIn();
    expect(idA, isNot(idB));
    expect(await a.ensureSignedIn(), idA, reason: 'second call keeps the session');

    // A profile is required before creating or joining.
    await expectLater(b.joinGroup('ABC234'), throwsA(isA<GroupException>()));

    await a.saveProfile(const Profile(name: 'Leon', color: '#7DD3FC'));
    await b.saveProfile(const Profile(name: 'Tim', color: '#3B82F6'));
    await a.saveProfile(const Profile(name: 'Leon', color: '#22C55E')); // upsert

    final g = await a.createGroup(name: 'Flachau 2027', areaId: 'snow-space-salzburg', startsOn: DateTime(2027, 1, 30));
    expect(GroupCode.isValid(g.code), isTrue, reason: g.code);
    expect(g.startsOn, DateTime(2027, 1, 30));

    // Sloppy code as typed from WhatsApp.
    final joined = await b.joinGroup(' ${GroupCode.format(g.code).toLowerCase()} ');
    expect(joined.id, g.id);
    await b.joinGroup(g.code); // joining twice is fine

    final members = await b.members(g.id);
    expect({for (final m in members) m.name: m.color}, {'Leon': '#22C55E', 'Tim': '#3B82F6'});

    // RLS: someone outside the group sees nothing.
    expect(await outsider.fetchGroup(g.id), isNull);
    expect(await outsider.members(g.id), isEmpty);

    await expectLater(
      b.joinGroup('ZZZZZZ'),
      throwsA(isA<GroupException>().having((e) => e.message, 'message', 'Geen groep gevonden met deze code.')),
    );

    await b.leaveGroup(g.id);
    expect(await b.fetchGroup(g.id), isNull);
    expect((await a.members(g.id)).map((m) => m.name), ['Leon']);
  }, skip: skip);

  test('no server: a Dutch offline message, no crash', () async {
    final dead = SupabaseGroupBackend(SupabaseClient('http://127.0.0.1:9', 'key'));
    await expectLater(
      dead.ensureSignedIn(),
      throwsA(isA<GroupException>().having((e) => e.message, 'message', GroupException.offline.message)),
    );
  });
}
