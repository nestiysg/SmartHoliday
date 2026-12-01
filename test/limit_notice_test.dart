// When the account reaches a limit, nestiy.com refuses with `code: plan_limit` and a message that
// names plans. The app shows only which limit was reached, plus the plain-text line
// "Manage your account at nestiy.com" (App Review 3.1.3(f)).

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_holiday/api/api_client.dart';
import 'package:smart_holiday/widgets/limit_notice.dart';

import 'screens_test.dart' show salesWords;

ApiClient _site(Map<String, dynamic> answer) => ApiClient(
  httpClient: MockClient((req) async => http.Response(jsonEncode(answer), 402, headers: {'content-type': 'application/json'})),
);

void main() {
  test('trip plans for the month: a neutral notice, never the server’s plan message', () async {
    final api = _site({
      'ok': false,
      'code': 'plan_limit',
      'quota': {'used': 2, 'limit': 2, 'plan': 'Free'},
      'error': 'You have used all 2 trip plans included in your Free plan this month. Upgrade your plan for more, or wait until the 1st of next month.',
    });
    try {
      await api.post('holiday', 'plan', {});
      fail('should refuse');
    } on ApiException catch (e) {
      expect(e.isPlanLimit, isTrue);
      expect(e.limit, AccountLimit.tripPlans);
      expect(e.message, 'Your account has reached this month’s limit for new trip plans.\nManage your account at nestiy.com');
      expect(salesWords.hasMatch(e.message), isFalse);
    }
  });

  test('Travel Bag storage: a neutral notice', () async {
    final api = _site({
      'ok': false,
      'code': 'plan_limit',
      'plan': 'free',
      'error': 'Your Free plan includes 10 MB of storage (Travel Bags and Smart Office together), and this would go over it. Remove documents you no longer need, or upgrade your plan for more space.',
    });
    try {
      await api.post('bag', 'add', {});
      fail('should refuse');
    } on ApiException catch (e) {
      expect(e.limit, AccountLimit.storage);
      expect(e.message, contains('storage limit'));
      expect(e.message, endsWith(limitNoticeAccountLine));
    }
  });

  test('no notice text sells anything', () {
    for (final l in AccountLimit.values) {
      final (title, message) = limitNoticeText(l);
      expect(salesWords.hasMatch(title) || salesWords.hasMatch(message), isFalse, reason: '$l');
    }
    // the account line (owner, 1 Dec 2026): exactly this, plain text, and no sales words
    expect(limitNoticeAccountLine, 'Manage your account at nestiy.com');
    expect(salesWords.hasMatch(limitNoticeAccountLine), isFalse);
  });

  test('other errors keep the server’s message', () async {
    final api = _site({'ok': false, 'error': 'Please accept the terms first.', 'code': 'terms_required'});
    try {
      await api.post('holiday', 'plan', {});
    } on ApiException catch (e) {
      expect(e.limit, isNull);
      expect(e.message, 'Please accept the terms first.');
    }
  });
}
