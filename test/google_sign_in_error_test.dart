// A failed Google sign-in shows a short message with Google's code, never the raw exception.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_holiday/services/auth_service.dart';

void main() {
  test('code 10 from a release build ("m2: 10: ")', () {
    final msg = AuthService.googleSignInError(PlatformException(code: 'sign_in_failed', message: 'm2: 10: '));
    expect(msg, 'Google sign-in failed (code 10). Please try again, or sign in with your email.');
  });

  test('code 10 from a debug build', () {
    final msg = AuthService.googleSignInError(PlatformException(code: 'sign_in_failed', message: 'com.google.android.gms.common.api.ApiException: 10: '));
    expect(msg, contains('(code 10)'));
  });

  test('no code: still a friendly message', () {
    final msg = AuthService.googleSignInError(PlatformException(code: 'sign_in_failed'));
    expect(msg, 'Google sign-in failed. Please try again, or sign in with your email.');
  });

  test('network', () {
    expect(AuthService.googleSignInError(PlatformException(code: 'network_error')), contains('internet'));
  });
}
