import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../api/api_client.dart';
import '../app/config.dart';
import '../models/user.dart';

/// The signed-in Nestiy account. Same accounts as the website: sign-in goes through
/// `api/auth.php`, which returns a token for the app.
///
/// The account is also remembered on the phone, so the app opens (and offline trips can be
/// used) without internet. The server is asked again as soon as it can be reached.
class AuthService extends GetxService {
  AuthService(this.api, {FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  final ApiClient api;
  final FlutterSecureStorage _storage;
  static const _tokenKey = 'nestiy_holiday_token';
  static const _userKey = 'nestiy_holiday_user';

  final Rxn<AppUser> user = Rxn<AppUser>();

  /// Called when the person signs out or deletes the account, so the account's downloads
  /// can be removed from the phone. (When a sign-in simply ends, for example after a password
  /// change elsewhere, the downloads stay until the next sign-in decides.)
  Future<void> Function()? onSignedOut;

  bool get signedIn => user.value != null;

  GoogleSignIn? _google;
  bool _checkingSession = false;

  /// Restores the saved sign-in. Offline, the remembered account is used.
  Future<void> restore() async {
    api.onUnauthorized = _onUnauthorized;
    String? saved, savedUser;
    try {
      saved = await _storage.read(key: _tokenKey).timeout(const Duration(seconds: 5));
      savedUser = await _storage.read(key: _userKey).timeout(const Duration(seconds: 5));
    } catch (_) {
      saved = null;
    }
    if (saved == null) return;
    api.token = saved;
    if (savedUser != null) {
      try {
        user.value = AppUser.fromJson((jsonDecode(savedUser) as Map).cast<String, dynamic>());
      } catch (_) {}
    }
    try {
      // never hold up the app's start for long: the account is checked again later
      await refresh().timeout(const Duration(seconds: 8));
    } on ApiException catch (e) {
      // Offline: keep the remembered account.
      if (!e.offline) await _clear();
    } catch (_) {
      // slow or unexpected network trouble: keep the remembered account
    }
  }

  /// Reloads the account (plan, usage) from the server.
  Future<void> refresh() async {
    final res = await api.get('auth', 'me');
    final u = res['user'];
    if (u is Map) {
      await _setUser(u.cast<String, dynamic>());
    } else {
      await _clear();
    }
  }

  Future<void> login(String email, String password) async {
    await _finish(await api.post('auth', 'login', {'email': email.trim().toLowerCase(), 'password': password}));
  }

  Future<void> register({required String name, required String email, required String password, required String country}) async {
    await _finish(await api.post('auth', 'register', {'email': email.trim().toLowerCase(), 'password': password, 'country': country}));
    if (name.trim().isNotEmpty) {
      try {
        final res = await api.post('auth', 'update_name', {'name': name.trim()});
        if (res['user'] is Map) await _setUser((res['user'] as Map).cast<String, dynamic>());
      } catch (_) {
        // The account exists; the name can be set later on the website.
      }
    }
  }

  /// Returns false if the person closed the Google sheet.
  Future<bool> signInWithGoogle() async {
    final google = await _googleClient();
    await google.signOut().catchError((_) => null); // always show the account picker
    GoogleSignInAccount? account;
    try {
      account = await google.signIn();
    } on PlatformException catch (e) {
      if (e.code == 'sign_in_canceled') return false;
      throw ApiException(googleSignInError(e));
    }
    if (account == null) return false;
    final idToken = (await account.authentication).idToken;
    if (idToken == null) throw ApiException('Google did not return a sign-in token. Please try again.');
    await _finish(await api.post('auth', 'google', {'credential': idToken}));
    return true;
  }

  // The token Google gives the app must be addressed to the website's client ID,
  // because that is what auth.php checks. The website tells us which one it uses.
  Future<GoogleSignIn> _googleClient() async {
    if (_google != null) return _google!;
    final cfg = await api.get('auth', 'config');
    final clientId = (cfg['googleClientId'] as String?) ?? '';
    if (clientId.isEmpty) throw ApiException('Google sign-in is not set up on the Nestiy website yet.');
    return _google = GoogleSignIn(scopes: const ['email', 'profile'], clientId: Platform.isIOS ? AppConfig.googleIosClientId : null, serverClientId: clientId);
  }

  /// A short message for a failed Google sign-in, never the raw PlatformException. Google's status
  /// code (e.g. 10, "developer error": the app's signing key isn't registered for Google sign-in)
  /// is read from the message, as release builds shorten Google's class names ("m2: 10: ").
  static String googleSignInError(PlatformException e) {
    final code = RegExp(r'(?:^|:\s*)(\d{1,5})\s*:').firstMatch(e.message ?? '')?.group(1);
    final which = code != null ? ' (code $code)' : '';
    if (e.code == 'network_error' || code == '7') return 'Google sign-in needs an internet connection. Please try again.';
    return 'Google sign-in failed$which. Please try again, or sign in with your email.';
  }

  /// Returns false if the person closed the Apple sheet.
  Future<bool> signInWithApple() async {
    final rawNonce = _nonce();
    AuthorizationCredentialAppleID cred;
    try {
      cred = await SignInWithApple.getAppleIDCredential(
        scopes: const [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
        nonce: sha256.convert(utf8.encode(rawNonce)).toString(),
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return false;
      rethrow;
    }
    final token = cred.identityToken;
    if (token == null) throw ApiException('Apple did not return a sign-in token. Please try again.');
    // Apple shares the name only the first time someone signs in to the app.
    final name = [cred.givenName, cred.familyName].whereType<String>().join(' ').trim();
    await _finish(await api.post('auth', 'apple', {'identityToken': token, 'name': name, 'nonce': rawNonce}));
    return true;
  }

  Future<void> logout() async {
    try {
      await api.post('auth', 'logout');
    } catch (_) {
      // Signing out locally is what matters.
    }
    await _google?.signOut().catchError((_) => null);
    await _clear();
    await onSignedOut?.call();
  }

  /// Permanently deletes the account and everything saved in it (website too).
  Future<void> deleteAccount({String? password}) async {
    await api.post('auth', 'delete_account', {'confirm': 'DELETE', if (password != null && password.isNotEmpty) 'password': password});
    await _google?.signOut().catchError((_) => null);
    await _clear();
    await onSignedOut?.call();
  }

  Future<void> _finish(Map<String, dynamic> res) async {
    final t = res['token'] as String?;
    if (t == null) throw ApiException('Sign-in failed: the server did not return a token. Please update the website.');
    api.token = t;
    try {
      await _storage.write(key: _tokenKey, value: t);
    } catch (_) {
      // Keychain unavailable: stay signed in for this run only.
    }
    final u = res['user'];
    if (u is Map) await _setUser(u.cast<String, dynamic>());
  }

  Future<void> _setUser(Map<String, dynamic> j) async {
    user.value = AppUser.fromJson(j);
    try {
      await _storage.write(key: _userKey, value: jsonEncode(j));
    } catch (_) {}
  }

  Future<void> _clear() async {
    api.token = null;
    user.value = null;
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    } catch (_) {}
  }

  // A 401 can also mean "wrong current password", so ask the server whether the
  // sign-in itself has ended before signing out.
  Future<void> _onUnauthorized() async {
    if (_checkingSession || api.token == null) return;
    _checkingSession = true;
    try {
      final res = await api.get('auth', 'me');
      if (res['user'] == null) await _clear();
    } catch (_) {
      // Leave things as they are; the next request will tell.
    } finally {
      _checkingSession = false;
    }
  }

  String _nonce([int length = 32]) {
    const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final r = Random.secure();
    return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
  }
}
