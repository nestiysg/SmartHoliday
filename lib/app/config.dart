import 'dart:io' show Platform;

/// App-wide settings. Smart Holiday talks to the same PHP API (and so the same accounts,
/// trips, Travel Bags and plan limits) as Smart Holiday on the website.
class AppConfig {
  AppConfig._();

  /// Website the API lives on. Override for testing with
  /// `--dart-define=NESTIY_SITE=http://10.0.2.2:8099`.
  static const String siteUrl = String.fromEnvironment('NESTIY_SITE', defaultValue: 'https://www.nestiy.com');

  static String get apiBase => '$siteUrl/api';

  /// Smart Holiday on the website.
  static String get webHolidayUrl => '$siteUrl/smart-holiday.html';

  static const String privacyUrl = 'https://www.nestiy.com/privacy-policy.html';
  static const String termsUrl = 'https://www.nestiy.com/terms.html';
  static const String supportEmail = 'hello@nestiy.com';

  /// Sent as `X-Nestiy-Client`. The website gives apps a sign-in token (instead of a
  /// cookie) only for the client name it knows, which is Smart Office's
  /// (`is_app_client()` in the website's api/lib.php). Once the website also accepts
  /// `smart-holiday-app`, build with `--dart-define=NESTIY_CLIENT=smart-holiday-app`.
  static const String clientName = String.fromEnvironment('NESTIY_CLIENT', defaultValue: 'smart-office-app');

  /// Whether the app may point people to the website to buy or upgrade a plan
  /// (see the Smart Office app's notes on store rules).
  static const bool showWebUpgradeLink = bool.fromEnvironment('WEB_UPGRADE_LINK', defaultValue: true);

  /// The iOS OAuth client ID from Google Cloud (same project as the website's Google client
  /// ID). It must match `GIDClientID` and the URL scheme in ios/Runner/Info.plist. Until it is
  /// set, the Google button is hidden on iOS.
  static const String googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

  static bool get googleSignInAvailable => !Platform.isIOS || googleIosClientId.isNotEmpty;

  /// Sign in with Apple is offered on iPhone / iPad only.
  static bool get appleSignInAvailable => Platform.isIOS;

  /// Sent as `X-Nestiy-Device` so people can tell their signed-in devices apart.
  static String get deviceLabel => Platform.isIOS ? 'Smart Holiday for iPhone' : 'Smart Holiday for Android';
}
