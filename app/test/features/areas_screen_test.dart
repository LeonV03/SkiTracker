import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/config/app_theme.dart';
import 'package:skitracker/features/areas/areas_controller.dart';
import 'package:skitracker/features/areas/areas_screen.dart';

import 'fakes.dart';

Future<void> pumpScreen(WidgetTester tester, AreasController c, {ValueChanged<String>? onOpen}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark(),
    home: Scaffold(body: AreasScreen(controller: c, onOpenMap: onOpen ?? (_) {})),
  ));
  await c.load();
  await tester.pump();
}

void main() {
  testWidgets('not downloaded: name, places, size and a download button', (tester) async {
    final c = controllerWith(FakeAreaStore(), [areaJson('ssz', 'Snow Space Salzburg')]);
    await pumpScreen(tester, c);
    expect(find.text('Skigebieden'), findsOneWidget);
    expect(find.text('SKI AMADÉ'), findsOneWidget);
    expect(find.text('Snow Space Salzburg'), findsOneWidget);
    expect(find.text('Flachau · Wagrain · 12 MB'), findsOneWidget);
    expect(find.byTooltip('Snow Space Salzburg downloaden'), findsOneWidget);
    expect(find.text('Offline klaar'), findsNothing);
  });

  testWidgets('downloading shows progress and can be stopped', (tester) async {
    final store = FakeAreaStore()..hold = Completer<void>();
    final c = controllerWith(store, [areaJson('ssz', 'Snow Space Salzburg')]);
    await pumpScreen(tester, c);

    await tester.tap(find.byTooltip('Snow Space Salzburg downloaden'));
    await tester.pump();
    expect(find.text('Bezig met downloaden… 42%'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await tester.tap(find.byTooltip('Download stoppen'));
    store.hold!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('Bezig met downloaden… 42%'), findsNothing);
    expect(find.byTooltip('Snow Space Salzburg downloaden'), findsOneWidget);
    expect(store.areas, isEmpty);
  });

  testWidgets('finished download: Offline klaar and Open kaart', (tester) async {
    final c = controllerWith(FakeAreaStore(), [areaJson('ssz', 'Snow Space Salzburg')]);
    String? opened;
    await pumpScreen(tester, c, onOpen: (id) => opened = id);

    await tester.tap(find.byTooltip('Snow Space Salzburg downloaden'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Offline klaar'), findsOneWidget);
    expect(find.text('Verwijderen'), findsOneWidget);

    await tester.tap(find.text('Open kaart'));
    expect(opened, 'ssz');
  });

  testWidgets('broken download shows the error and a retry button', (tester) async {
    final store = FakeAreaStore()..failWith = 'De download is beschadigd. Probeer het opnieuw.';
    final c = controllerWith(store, [areaJson('ssz', 'Snow Space Salzburg')]);
    await pumpScreen(tester, c);
    await tester.tap(find.byTooltip('Snow Space Salzburg downloaden'));
    await tester.pump();
    await tester.pump();
    expect(find.text('De download is beschadigd. Probeer het opnieuw.'), findsOneWidget);
    expect(find.byTooltip('Opnieuw downloaden'), findsOneWidget);
  });

  testWidgets('newer version in areas.json offers Bijwerken', (tester) async {
    final store = FakeAreaStore();
    install(store, 'ssz', 'Snow Space Salzburg', version: 1);
    final c = controllerWith(store, [areaJson('ssz', 'Snow Space Salzburg', version: 2)]);
    await pumpScreen(tester, c);
    expect(find.text('Bijwerken'), findsOneWidget);
    expect(find.textContaining('Nieuwe versie beschikbaar'), findsOneWidget);
    expect(find.text('Open kaart'), findsOneWidget);
  });

  testWidgets('search filters on name and place', (tester) async {
    final c = controllerWith(FakeAreaStore(), [
      areaJson('ssz', 'Snow Space Salzburg'),
      {...areaJson('gastein', 'Gastein'), 'places': ['Bad Gastein']},
    ]);
    await pumpScreen(tester, c);
    expect(find.text('Gastein'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'bad gas');
    await tester.pump();
    expect(find.text('Gastein'), findsOneWidget);
    expect(find.text('Snow Space Salzburg'), findsNothing);
  });

  testWidgets('remove asks first', (tester) async {
    final store = FakeAreaStore();
    install(store, 'ssz', 'Snow Space Salzburg');
    final c = controllerWith(store, [areaJson('ssz', 'Snow Space Salzburg')]);
    await pumpScreen(tester, c);
    await tester.tap(find.text('Verwijderen'));
    await tester.pumpAndSettle();
    expect(find.text('Snow Space Salzburg verwijderen?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Verwijderen'));
    await tester.pumpAndSettle();
    expect(store.areas, isEmpty);
    expect(find.text('Offline klaar'), findsNothing);
  });
}
