/// Build-time configuration, supplied with --dart-define so no key is
/// committed:
///
///   flutter run \
///     --dart-define=SUPABASE_URL=https://xxx.supabase.co \
///     --dart-define=SUPABASE_ANON_KEY=eyJ...
///
/// With both empty the app runs on mock data exactly as it did before, which
/// keeps `flutter test` and the route-walk harness working offline.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// True when a Supabase project is configured. Everything in
  /// `lib/data/remote/` falls back to `MockData` when this is false.
  static bool get hasBackend =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Seeded demo student used by the quick-login shortcut, so testing the app
  /// does not need a real SMS. Supplied with --dart-define like everything
  /// else here; absent by default, which leaves quick login switched off.
  static const demoEmail = String.fromEnvironment('DEMO_EMAIL');
  static const demoPassword = String.fromEnvironment('DEMO_PASSWORD');

  /// The **web** OAuth client of the Google Cloud project behind Supabase's
  /// Google provider. Native sign-in asks Google for an ID token addressed to
  /// this client, which is the audience Supabase accepts. Client IDs are
  /// public, so a default is fine; override it for another project.
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '778886774711-2b8s12ria26qk6nlaods66gpbbplqs00.apps.googleusercontent.com',
  );

  /// The website, shared from More → Share App.
  static const siteUrl = String.fromEnvironment(
    'SITE_URL',
    defaultValue: 'https://abacademy.in',
  );

  /// Whether the Notes library is open. Off shows "Notes are coming soon";
  /// build with --dart-define=NOTES_LIVE=true once the PDFs are uploaded.
  /// Notes attached to a lecture open either way.
  static const notesLive = bool.fromEnvironment('NOTES_LIVE');

  /// Sign in with WhatsApp (the code arrives on WhatsApp through the Supabase
  /// Send SMS hook). On by default; build with --dart-define=PHONE_LOGIN=false
  /// to show it as "coming soon" instead.
  static const phoneLogin = bool.fromEnvironment(
    'PHONE_LOGIN',
    defaultValue: true,
  );

  /// Selling courses inside the app through Google Play Billing (see
  /// lib/data/remote/play_store.dart). On by default; build with
  /// --dart-define=IN_APP_PURCHASE=false to hide checkout.
  static const inAppPurchase = bool.fromEnvironment(
    'IN_APP_PURCHASE',
    defaultValue: true,
  );

  /// Offers BillDesk beside Google Play on Google's own choice screen (user
  /// choice billing, India). Build with --dart-define=BILLDESK=true only once
  /// Google has confirmed the app's enrolment in Play Console → Alternative
  /// billing; until then purchases go through Google Play alone.
  static const billDesk = bool.fromEnvironment('BILLDESK');

  static bool get hasDemoLogin =>
      demoEmail.isNotEmpty && demoPassword.isNotEmpty;
}
