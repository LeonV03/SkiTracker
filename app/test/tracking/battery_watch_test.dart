import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/tracking/device/battery_watch.dart';
import 'package:skitracker/tracking/recorder.dart';

import '../features/device_fakes.dart';

void main() {
  final t0 = DateTime(2027, 1, 30, 9);
  BatterySample at(int minutes, int percent) => BatterySample(t0.add(Duration(minutes: minutes)), percent);

  group('estimateEmptyAt', () {
    test('needs 20 minutes and 2 % before it guesses', () {
      expect(estimateEmptyAt([at(0, 100)]), isNull);
      expect(estimateEmptyAt([at(0, 100), at(19, 90)]), isNull);
      expect(estimateEmptyAt([at(0, 100), at(60, 99)]), isNull);
    });

    test('straight line: 10 % per hour from 80 % lasts 8 more hours', () {
      expect(estimateEmptyAt([at(0, 90), at(30, 85), at(60, 80)]), t0.add(const Duration(hours: 9)));
    });
  });

  group('batteryLabel', () {
    final now = DateTime(2027, 1, 30, 11);

    test('only the percentage without an estimate', () {
      expect(batteryLabel(64, null, now: now), (text: 'Accu 64%', low: false));
      expect(batteryLabel(12, null, now: now).low, isTrue);
    });

    test('until when, rounded down to 10 minutes; orange before 17:00', () {
      expect(batteryLabel(64, DateTime(2027, 1, 30, 16, 47), now: now), (text: 'Accu 64% · tot ~16:40', low: true));
      expect(batteryLabel(64, DateTime(2027, 1, 30, 18, 5), now: now), (text: 'Accu 64% · tot ~18:00', low: false));
    });

    test('lasts into the evening or longer: enough for today', () {
      expect(batteryLabel(90, DateTime(2027, 1, 30, 21), now: now).text, 'Accu 90% · genoeg voor vandaag');
      expect(batteryLabel(90, DateTime(2027, 1, 31, 8), now: now).text, 'Accu 90% · genoeg voor vandaag');
    });
  });

  group('BatteryWatch', () {
    test('charging in between starts a new trend', () {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final w = BatteryWatch(recorder: Recorder(db: db), device: FakeDevice());
      w.add(at(0, 90));
      w.add(at(60, 80));
      expect(w.emptyAt, isNotNull);
      w.add(at(70, 95));
      expect(w.percent, 95);
      expect(w.emptyAt, isNull);
    });
  });
}
