/// Build-time configuration, all from one file:
///
///   flutter run --dart-define-from-file=app_config.json
///
/// Copy `app_config.example.json` to `app_config.json` (gitignored) and fill
/// it in. The app name and package for the store live separately in
/// `android/app_identity.properties`; keep [appName] the same as there.
abstract final class Config {
  static const appName = String.fromEnvironment('APP_NAME', defaultValue: 'Study App');

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Public pages Play requires: the privacy policy, and a web page where
  /// someone can ask for their account to be deleted without the app.
  static const privacyPolicyUrl = String.fromEnvironment('PRIVACY_POLICY_URL');
  static const deleteAccountUrl = String.fromEnvironment('DELETE_ACCOUNT_URL');
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');

  /// Origin the lesson player page claims; YouTube refuses embeds without a
  /// referrer. Use the client's own website.
  static const webOrigin = String.fromEnvironment('WEB_ORIGIN', defaultValue: 'https://example.com');

  static bool get hasBackend => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
