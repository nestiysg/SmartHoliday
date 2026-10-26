import 'package:flutter_test/flutter_test.dart';
import 'package:smart_holiday/services/store_service.dart';

void main() {
  test('the account token is the one the website expects (apple_account_token)', () {
    // php: apple_account_token(42) in the website's api/apple_iap.php (v73)
    expect(StoreService.accountToken(42), '793a12c1-8c7f-0ae9-c730-5b90c8ec1d5e');
  });

  test('the products buy the website plans', () {
    expect(StoreService.products, {
      'com.nestiy.smartholiday.pro.1month': 'pro-monthly',
      'com.nestiy.smartholiday.pro.12months': 'pro-yearly',
    });
  });
}
