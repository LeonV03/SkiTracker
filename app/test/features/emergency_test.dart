import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/data/areas/area_models.dart';
import 'package:skitracker/features/map/emergency_sheet.dart';

void main() {
  test('manifest emergency numbers are read; old packages have none', () {
    Map<String, dynamic> base() => {
          'format': 1,
          'id': 'a',
          'name': 'A',
          'version': 2,
          'bbox': [1, 2, 3, 4],
          'center': [2, 3],
          'attribution': 'x',
          'files': const [],
        };
    expect(AreaManifest.fromJson(base()).emergency, isEmpty);
    final m = AreaManifest.fromJson(base()
      ..['emergency'] = [
        {'label': 'Pistenrettung', 'number': '144', 'note': 'Op de piste'},
        {'label': 'kapot'},
      ]);
    expect(m.emergency.map((e) => e.number), ['144']);
    expect(m.emergency.single.note, 'Op de piste');
  });

  test('112 is always in the list, at the end, and never twice', () {
    expect(EmergencyNumber.forArea(const []).map((e) => e.number), ['112']);
    expect(EmergencyNumber.forArea(const [EmergencyNumber('P', '144'), EmergencyNumber('B', '140')]).map((e) => e.number),
        ['144', '140', '112']);
    expect(EmergencyNumber.forArea(const [EmergencyNumber('EU', '1 1 2')]).length, 1);
  });

  testWidgets('tapping a number dials it', (tester) async {
    final dialed = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: EmergencySheet(
          areaName: 'Snow Space Salzburg',
          numbers: EmergencyNumber.forArea(const [EmergencyNumber('Pistenrettung (Rode Kruis)', '144')]),
          dial: (n) async {
            dialed.add(n);
            return true;
          },
        ),
      ),
    ));
    expect(find.text('Noodnummers'), findsOneWidget);
    expect(find.text('144'), findsOneWidget);
    expect(find.text('112'), findsOneWidget);
    await tester.tap(find.text('144'));
    await tester.pump();
    expect(dialed, ['144']);
  });
}
