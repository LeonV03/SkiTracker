import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/config/app_theme.dart';
import 'package:skitracker/data/remote/live_models.dart';
import 'package:skitracker/features/group/friends_controller.dart';
import 'package:skitracker/features/map/friend_sheet.dart';

void main() {
  final now = DateTime(2027, 1, 20, 11, 0);
  Friend friend(String id, double lat, double lon, {Duration ago = const Duration(minutes: 3), LiveStatus? status}) =>
      Friend(
        userId: id,
        name: id,
        color: '#D946EF',
        lat: lat,
        lon: lon,
        status: status ?? LiveStatus.lift,
        speedKmh: 12,
        recordedAt: now.subtract(ago),
      );

  group('tap on a friend', () {
    // At zoom 15 near 47° one screen pixel is about 2 m.
    final tim = friend('tim', 47.3500, 13.4000);
    final sam = friend('sam', 47.3510, 13.4000); // ~110 m north

    test('a tap on the dot finds that friend', () {
      expect(friendAt([tim, sam], 47.35005, 13.4000, 15)?.userId, 'tim');
      expect(friendAt([tim, sam], 47.35095, 13.4000, 15)?.userId, 'sam');
    });

    test('a tap next to the dots finds nobody', () {
      expect(friendAt([tim, sam], 47.3530, 13.4000, 15), isNull);
    });

    test('zoomed out, a tap a bit further away still hits', () {
      expect(friendAt([tim], 47.3520, 13.4000, 12)?.userId, 'tim');
      expect(friendAt([tim], 47.3520, 13.4000, 16), isNull);
    });

    test('a friend without a position cannot be tapped', () {
      const nobody = Friend(userId: 'x', name: 'X', color: '#000000');
      expect(friendAt([nobody], 47.35, 13.4, 15), isNull);
    });
  });

  test('last updated: time and how long ago', () {
    expect(updatedLine(DateTime(2027, 1, 20, 10, 42), now), 'Bijgewerkt om 10:42 · 18 min geleden');
    expect(updatedLine(DateTime(2027, 1, 20, 10, 59, 30), now), 'Bijgewerkt om 10:59 · zojuist');
    expect(updatedLine(DateTime(2027, 1, 19, 16, 5), now), 'Bijgewerkt om 19 jan 16:05 · 18 uur geleden');
  });

  testWidgets('sheet: name, status and last update; a warning when old', (tester) async {
    Future<void> show(Friend f) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(body: FriendSheet(friend: f, now: now)),
        ));

    await show(friend('Tim', 47.35, 13.4));
    expect(find.text('Tim'), findsOneWidget);
    expect(find.text('In de lift · 12 km/u'), findsOneWidget);
    expect(find.text('Bijgewerkt om 10:57 · 3 min geleden'), findsOneWidget);
    expect(find.textContaining('ouder dan 10 minuten'), findsNothing);

    await show(friend('Sam', 47.35, 13.4, ago: const Duration(minutes: 40), status: LiveStatus.hut));
    expect(find.text('In een hut'), findsOneWidget, reason: 'no speed in a hut');
    expect(find.textContaining('ouder dan 10 minuten'), findsOneWidget);
  });
}
