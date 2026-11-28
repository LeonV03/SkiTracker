/// Build-time configuration, read from `--dart-define-from-file=../env/<name>.json`.
class AppConfig {
  const AppConfig({
    required this.appEnv,
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    required this.areasIndexUrl,
    required this.enableGpsReplay,
  });

  /// Values compiled into the app via `--dart-define-from-file`.
  factory AppConfig.fromEnvironment() => const AppConfig(
        appEnv: String.fromEnvironment('APP_ENV', defaultValue: 'dev'),
        supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
        supabasePublishableKey:
            String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
        areasIndexUrl: String.fromEnvironment('AREAS_INDEX_URL'),
        enableGpsReplay: bool.fromEnvironment('ENABLE_GPS_REPLAY'),
      );

  final String appEnv;
  final String supabaseUrl;
  final String supabasePublishableKey;
  final String areasIndexUrl;
  final bool enableGpsReplay;

  bool get isProduction => appEnv == 'prod';

  /// Where areas.json lives, or null when not configured.
  Uri? get areasIndexUri => areasIndexUrl.isEmpty ? null : Uri.tryParse(areasIndexUrl);

  bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
