import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/config/app_config.dart';
import 'package:skitracker/main.dart';

void main() {
  testWidgets('shows app name and test environment', (tester) async {
    const config = AppConfig(
      appEnv: 'test',
      supabaseUrl: 'http://127.0.0.1:54321',
      supabasePublishableKey: 'key',
      areasIndexUrl: 'http://localhost:8000/areas.json',
      enableGpsReplay: true,
    );
    await tester.pumpWidget(const SkiTrackerApp(config: config));
    expect(find.text('SkiTracker'), findsOneWidget);
    expect(find.text('test'), findsOneWidget);
    expect(find.text('http://127.0.0.1:54321'), findsOneWidget);
  });

  testWidgets('hides environment card in production', (tester) async {
    const config = AppConfig(
      appEnv: 'prod',
      supabaseUrl: 'https://x.supabase.co',
      supabasePublishableKey: 'key',
      areasIndexUrl: '',
      enableGpsReplay: false,
    );
    await tester.pumpWidget(const SkiTrackerApp(config: config));
    expect(find.text('SkiTracker'), findsOneWidget);
    expect(find.text('Omgeving'), findsNothing);
  });

  test('defaults without dart-defines', () {
    final config = AppConfig.fromEnvironment();
    expect(config.appEnv, 'dev');
    expect(config.hasSupabase, isFalse);
  });
}
