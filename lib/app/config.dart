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

  /// Sent as `X-Nestiy-Client`: the website gives app clients a sign-in token instead of a
  /// cookie (`APP_CLIENTS` in the website's api/lib.php, website release 59 or later).
  static const String clientName = String.fromEnvironment('NESTIY_CLIENT', defaultValue: 'smart-holiday-app');

  /// Whether the app may point people to the website to buy or upgrade a plan
  /// (see the Smart Office app's notes on store rules).
  static const bool showWebUpgradeLink = bool.fromEnvironment('WEB_UPGRADE_LINK', defaultValue: true);

  /// The iOS OAuth client ID from Google Cloud (same project as the website's Google client
  /// ID), for com.nestiy.smartholiday. It must match `GIDClientID` and the URL scheme in
  /// ios/Runner/Info.plist; change all three together.
  static const String googleIosClientId = '599386397163-ab12378vfr3j4frss69prtcpmnj04hnv.apps.googleusercontent.com';

  // Android needs no client ID in the app: Google matches the package name and signing key's
  // SHA-1 to the Android OAuth client (599386397163-36d86qcctqmk8e4abeqg157kjh08ub76) in the
  // same Google Cloud project.

  static bool get googleSignInAvailable => !Platform.isIOS || googleIosClientId.isNotEmpty;

  /// Sign in with Apple is offered on iPhone / iPad only.
  static bool get appleSignInAvailable => Platform.isIOS;

  /// Sent as `X-Nestiy-Device` so people can tell their signed-in devices apart.
  static String get deviceLabel => Platform.isIOS ? 'Smart Holiday for iPhone' : 'Smart Holiday for Android';
}
