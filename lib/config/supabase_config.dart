/// Supabase connection config for Teal by spefifjid.
///
/// Option A (Recommended): Pass via `--dart-define`:
///   flutter run -d chrome \
///     --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
///     --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY
///
/// Option B: Paste your Project URL & Publishable Key directly into
/// [_defaultUrl] and [_defaultPublishableKey] below, OR enter them once inside
/// the in-app Supabase Server Setup dialog (encrypted on-device).
/// NEVER put a Supabase secret / service_role key inside a client app.
class SupabaseConfig {
  const SupabaseConfig._();

  static const String _defaultUrl = '';
  static const String _defaultPublishableKey = '';

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: _defaultUrl,
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: _defaultPublishableKey,
  );

  /// Custom redirect scheme for mobile Google/Gmail OAuth callbacks.
  static const String oauthRedirectUrl = 'io.teal.spefifjid://login-callback';

  static String? runtimeUrl;
  static String? runtimePublishableKey;

  static String get activeUrl =>
      (runtimeUrl != null && runtimeUrl!.trim().isNotEmpty)
          ? runtimeUrl!.trim()
          : url.trim();

  static String get activePublishableKey =>
      (runtimePublishableKey != null &&
              runtimePublishableKey!.trim().isNotEmpty)
          ? runtimePublishableKey!.trim()
          : publishableKey.trim();

  static bool get isConfigured =>
      activeUrl.startsWith('https://') && activePublishableKey.isNotEmpty;
}
