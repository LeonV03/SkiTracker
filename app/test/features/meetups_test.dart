import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/data/local/settings_store.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/data/remote/live_models.dart';
import 'package:skitracker/data/remote/outbox_sync.dart';
import 'package:skitracker/features/group/meetups_controller.dart';
import 'package:skitracker/features/map/meetup_sheet.dart';

import 'group_fakes.dart';

void main() {
  late AppDatabase db;
  late FakeGroupBackend backend;
  late MemorySettingsStore settings;
  final now = DateTime(2027, 1, 15, 10, 7);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    backend = FakeGroupBackend();
    settings = MemorySettingsStore(profile: leon);
  });
  tearDown(() async {
    // Let send attempts that run in the background finish first.
    await pumpEventQueue();
    await db.close();
  });

  Future<MeetupsController> controller() async {
    final group = await groupController(backend: backend, settings: settings);
    await group.create(name: 'Flachau 2027', areaId: 'ssz');
    final outbox = OutboxSync(db: db, backend: backend, canSend: () => group.group != null, now: () => now);
    final c = MeetupsController(group: group, settings: settings, outbox: outbox, backend: backend, now: () => now);
    await pumpEventQueue();
    return c;
  }

  test('made without signal: visible at once, sent when there is signal', () async {
    final c = await controller();
    backend.offline = true;
    await c.create(lat: 47.34, lon: 13.39, place: ' Birkhahnalm ', meetAt: now.add(const Duration(hours: 2)));
    await pumpEventQueue();
    expect(c.next?.place, 'Birkhahnalm');
    expect(backend.serverMeetups, isEmpty);
    expect(c.outbox.pending, 1);

    // A refresh while offline keeps it.
    await c.refresh();
    expect(c.meetups.length, 1);

    backend.offline = false;
    await c.outbox.flush(force: true);
    await pumpEventQueue();
    expect(backend.serverMeetups.values.single.place, 'Birkhahnalm');
    expect(c.outbox.pending, 0);
    expect(c.meetups.single.id, backend.serverMeetups.keys.single);
  });

  test('removed before it was sent: nothing reaches the server', () async {
    final c = await controller();
    backend.offline = true;
    final m = await c.create(lat: 47.34, lon: 13.39, place: 'Top', meetAt: now.add(const Duration(hours: 1)));
    await c.remove(m!.id);
    expect(c.meetups, isEmpty);
    backend.offline = false;
    await c.outbox.flush(force: true);
    expect(backend.serverMeetups, isEmpty);
  });

  test('meetups from friends arrive; old ones disappear an hour after the time', () async {
    final c = await controller();
    final gid = c.group.group!.id;
    backend.serverMeetups['a'] = Meetup(
        id: 'a', groupId: gid, lat: 47.3, lon: 13.4, place: 'Lunch', meetAt: now.add(const Duration(hours: 3)));
    backend.serverMeetups['b'] = Meetup(
        id: 'b', groupId: gid, lat: 47.3, lon: 13.4, place: 'Koffie', meetAt: now.subtract(const Duration(minutes: 30)));
    await c.refresh();
    expect(c.meetups.map((m) => m.place), ['Koffie', 'Lunch'], reason: 'soonest first');
    expect(c.next!.place, 'Koffie');

    // Removed by a friend.
    backend.serverMeetups.remove('b');
    await c.refresh();
    expect(c.meetups.map((m) => m.place), ['Lunch']);
  });

  test('kept on the phone: a new controller shows the cached meetups offline', () async {
    final c = await controller();
    await c.create(lat: 47.34, lon: 13.39, place: 'Bovenstation', meetAt: now.add(const Duration(hours: 1)), note: 'Bij de ingang');
    backend.offline = true;
    final again = MeetupsController(group: c.group, settings: settings, outbox: c.outbox, backend: backend, now: () => now);
    await pumpEventQueue();
    expect(again.meetups.single.note, 'Bij de ingang');
  });

  test('Realtime only while the map is open in the foreground', () async {
    final c = await controller();
    expect(backend.meetupListeners, isEmpty);
    c.setMapVisible(true);
    await pumpEventQueue();
    expect(backend.meetupListeners.length, 1);
    c.setForeground(false);
    await pumpEventQueue();
    expect(backend.meetupListeners, isEmpty);
    c.setForeground(true);
    await pumpEventQueue();
    c.setMapVisible(false);
    await pumpEventQueue();
    expect(backend.meetupListeners, isEmpty);
  });

  test('without a group you cannot plan a meetup', () async {
    final group = await groupController(backend: backend, settings: settings);
    final outbox = OutboxSync(db: db, backend: backend, canSend: () => false);
    final c = MeetupsController(group: group, settings: settings, outbox: outbox, backend: backend);
    expect(c.canCreate, isFalse);
    expect(await c.create(lat: 1, lon: 1, place: 'x', meetAt: now), isNull);
  });

  testWidgets('pin sheet: text with the pin is required, then the pin is saved', (tester) async {
    late MeetupsController c;
    await tester.runAsync(() async => c = await controller());
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NewMeetupSheet(controller: c, lat: 47.34, lon: 13.39, now: () => now)),
    ));
    expect(find.text('Tekst bij de pin'), findsOneWidget);
    expect(find.text('Vandaag 10:30'), findsOneWidget, reason: 'default time');
    final button = find.widgetWithText(FilledButton, 'Pin zetten');
    expect(tester.widget<FilledButton>(button).onPressed, isNull, reason: 'no text yet');

    await tester.enterText(find.byType(TextField), 'Lunch bij Birkhahnalm');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tester.runAsync(() async {
      await tester.tap(button);
      await pumpEventQueue();
    });
    expect(c.meetups.single.place, 'Lunch bij Birkhahnalm');
    expect(c.meetups.single.lat, 47.34);
  });

  testWidgets('pin sheet: the nearest hut is filled in', (tester) async {
    late MeetupsController c;
    await tester.runAsync(() async => c = await controller());
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: NewMeetupSheet(controller: c, lat: 47.34, lon: 13.39, suggestedPlace: 'Birkhahnalm', now: () => now)),
    ));
    expect(find.text('Birkhahnalm'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Pin zetten')).onPressed, isNotNull);
  });

  group('times', () {
    test('default: the next half hour, at least 15 minutes away', () {
      expect(defaultMeetupTime(DateTime(2027, 1, 15, 10, 7)), DateTime(2027, 1, 15, 10, 30));
      expect(defaultMeetupTime(DateTime(2027, 1, 15, 10, 20)), DateTime(2027, 1, 15, 11, 0));
      expect(defaultMeetupTime(DateTime(2027, 1, 15, 23, 50)), DateTime(2027, 1, 16, 0, 30));
    });

    test('a time earlier than now means tomorrow', () {
      expect(meetupAt(const TimeOfDay(hour: 12, minute: 30), now), DateTime(2027, 1, 15, 12, 30));
      expect(meetupAt(const TimeOfDay(hour: 9, minute: 0), now), DateTime(2027, 1, 16, 9, 0));
    });

    test('Dutch labels', () {
      expect(meetupWhen(DateTime(2027, 1, 15, 12, 30), now), 'Vandaag 12:30');
      expect(meetupWhen(DateTime(2027, 1, 16, 9, 0), now), 'Morgen 9:00');
      expect(meetupWhen(DateTime(2027, 1, 19, 9, 0), now), 'di 19-1 9:00');
    });
  });

  group('Gezien', () {
    Future<MeetupsController> joined() async {
      final g = backend.addGroup('K7Q4ZM', 'Flachau 2027', members: {
        'tim': const Profile(name: 'Tim', color: '#F97316'),
        'sam': const Profile(name: 'Sam', color: '#D946EF'),
      });
      final group = await groupController(backend: backend, settings: settings);
      expect(await group.join('K7Q4ZM'), isTrue);
      final outbox = OutboxSync(db: db, backend: backend, canSend: () => group.group != null, now: () => now);
      final c = MeetupsController(group: group, settings: settings, outbox: outbox, backend: backend, now: () => now);
      backend.serverMeetups['tim-lunch'] = Meetup(
          id: 'tim-lunch', groupId: g.id, lat: 47.3, lon: 13.4, place: 'Birkhahnalm',
          meetAt: now.add(const Duration(hours: 2)), createdBy: 'tim');
      await pumpEventQueue();
      await c.refresh();
      return c;
    }

    test('a meetup of someone else asks for Gezien; the creator counts as seen', () async {
      final c = await joined();
      expect(c.unseen.map((m) => m.place), ['Birkhahnalm']);
      final list = c.seenList(c.meetups.single);
      expect({for (final s in list) s.member.name: s.seen}, {'Tim': true, 'Sam': false, 'Leon': false});
      expect(seenCount(list), '1 van 3 gezien');
    });

    test('my own meetup never asks me', () async {
      final c = await joined();
      await c.create(lat: 47.3, lon: 13.4, place: 'Top', meetAt: now.add(const Duration(hours: 1)));
      expect(c.unseen.map((m) => m.place), ['Birkhahnalm']);
    });

    test('Gezien without signal: the banner goes at once, the server hears it later', () async {
      final c = await joined();
      backend.offline = true;
      await c.markSeen('tim-lunch');
      await pumpEventQueue();
      expect(c.unseen, isEmpty);
      expect(c.outbox.pending, 1);

      // A refresh with the server's old state keeps my ✓.
      backend.offline = false;
      await c.refresh();
      expect(c.unseen, isEmpty);

      await c.outbox.flush(force: true);
      await pumpEventQueue();
      expect(backend.serverMeetups['tim-lunch']!.seenBy, contains('me'));
      expect(c.outbox.pending, 0);
      expect(seenCount(c.seenList(c.meetups.single)), '2 van 3 gezien');
    });

    test('kept on the phone: still seen after a restart offline', () async {
      final c = await joined();
      await c.markSeen('tim-lunch');
      await pumpEventQueue();
      backend.offline = true;
      final again = MeetupsController(group: c.group, settings: settings, outbox: c.outbox, backend: backend, now: () => now);
      await pumpEventQueue();
      expect(again.unseen, isEmpty);
    });

    test('the row sent to the server has no seen list', () {
      final m = Meetup(
          id: 'x', groupId: 'g', lat: 1, lon: 2, place: 'P', meetAt: now, seenBy: const {'a'});
      expect(m.toRow().containsKey('seen_by'), isFalse);
      expect(Meetup.fromJson(m.toJson())!.seenBy, {'a'});
      expect(
          Meetup.fromJson({
            ...m.toRow(),
            'meetup_seen': [
              {'user_id': 'b'},
            ],
          })!
              .seenBy,
          {'b'});
    });

    testWidgets('banner: big Gezien button, cannot be missed', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: MeetupSeenBanner(
            meetup: Meetup(
                id: 'x', groupId: 'g', lat: 1, lon: 2, place: 'Birkhahnalm', meetAt: now.add(const Duration(hours: 2))),
            byName: 'Tim',
            now: now,
            onSeen: () => tapped++,
          ),
        ),
      ));
      expect(find.text('Nieuw afspreekpunt'), findsOneWidget);
      expect(find.text('Birkhahnalm'), findsOneWidget);
      expect(find.textContaining('van Tim'), findsOneWidget);
      await tester.tap(find.byKey(const Key('meetup-seen')));
      expect(tapped, 1);
    });
  });
}
