import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/config/app_config.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/features/map/recording_launcher.dart';
import 'package:skitracker/tracking/recorder.dart';

import 'device_fakes.dart';
import 'fakes.dart';

void main() {
  late Recorder recorder;
  setUp(() => recorder = Recorder(db: AppDatabase(NativeDatabase.memory())));
  tearDown(() => recorder.db.close());

  Future<void> run(WidgetTester tester, RecordingLauncher launcher) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => launcher.warnPowerSave(context),
          child: const Text('start'),
        ),
      ),
    ));
    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();
  }

  RecordingLauncher launcher(FakeDevice d) => RecordingLauncher(
        recorder: recorder,
        repository: controllerWith(FakeAreaStore(), []).repository,
        config: const AppConfig(
          appEnv: 'test',
          supabaseUrl: '',
          supabasePublishableKey: '',
          areasIndexUrl: '',
          enableGpsReplay: false,
        ),
        device: d,
      );

  testWidgets('no dialog when battery saver is off', (tester) async {
    await run(tester, launcher(FakeDevice()));
    expect(find.text('Spaarstand staat aan'), findsNothing);
  });

  testWidgets('warns when battery saver is on and opens the settings', (tester) async {
    final d = FakeDevice(powerSave: true);
    await run(tester, launcher(d));
    expect(find.text('Spaarstand staat aan'), findsOneWidget);
    expect(find.textContaining('Zuinig'), findsNothing, reason: 'there is no battery mode to choose');
    await tester.tap(find.text('Spaarstand uitzetten'));
    await tester.pumpAndSettle();
    expect(find.text('Spaarstand staat aan'), findsNothing);
    expect(d.opened, 1);
  });

  testWidgets('"Toch starten" closes the warning without opening settings', (tester) async {
    final d = FakeDevice(powerSave: true);
    await run(tester, launcher(d));
    await tester.tap(find.text('Toch starten'));
    await tester.pumpAndSettle();
    expect(find.text('Spaarstand staat aan'), findsNothing);
    expect(d.opened, 0);
  });
}
