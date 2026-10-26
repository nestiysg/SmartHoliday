// App Store screenshots of the real screens, with sample data from a fake nestiy.com.
//
//   flutter test test/store_screenshots_test.dart --update-goldens --dart-define=STORE_SHOTS=../store/raw
//   python3 store/frame.py
//
// Writes store/raw/{iphone,iphone-large,ipad}/NN-name.png (skipped without STORE_SHOTS);
// store/frame.py then adds the captions and Nestiy (store/appstore/).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_holiday/api/api_client.dart';
import 'package:smart_holiday/app/theme.dart';
import 'package:smart_holiday/models/user.dart';
import 'package:smart_holiday/modules/account/upgrade_page.dart';
import 'package:smart_holiday/modules/bag/bag_page.dart';
import 'package:smart_holiday/modules/checklist/checklist_page.dart';
import 'package:smart_holiday/modules/home/home_shell.dart';
import 'package:smart_holiday/modules/trips/trip_page.dart';
import 'package:smart_holiday/offline/offline_store.dart';
import 'package:smart_holiday/offline/trip_repository.dart';
import 'package:smart_holiday/offline/vault.dart';
import 'package:smart_holiday/services/auth_service.dart';
import 'package:smart_holiday/services/holiday_api.dart';
import 'package:smart_holiday/services/store_service.dart';
import 'package:smart_holiday/services/theme_controller.dart';

import 'screens_test.dart' show loadFonts;
import 'support/fake_server.dart';

const _out = String.fromEnvironment('STORE_SHOTS');

/// The devices App Store Connect asks for: (folder, logical size, pixel ratio, safe area).
const _devices = [
  ('iphone', Size(402, 874), 3.0, EdgeInsets.only(top: 62, bottom: 34)), // 6.3" → 1206 × 2622
  ('iphone-large', Size(440, 956), 3.0, EdgeInsets.only(top: 62, bottom: 34)), // 6.9" → 1320 × 2868
  ('ipad', Size(1032, 1376), 2.0, EdgeInsets.only(top: 24, bottom: 20)), // 13" → 2064 × 2752
];

/// The Pro plans as the App Store shows them (Singapore prices: S$9.98 and S$99.98).
class _Store extends StoreService {
  _Store(super.api, super.auth);

  @override
  Future<void> load() async {
    ProductDetails product(String id, String price, double raw) =>
        ProductDetails(id: id, title: 'Pro', description: 'Nestiy Pro', price: price, rawPrice: raw, currencyCode: 'SGD', currencySymbol: r'S$');
    plans.assignAll([
      ProPlan(id: 'pro-monthly', name: 'Pro — 1 month', months: 1, storageMb: 1024, tripsPerMonth: null, product: product('com.nestiy.smartholiday.pro.1month', r'S$9.98', 9.98)),
      ProPlan(id: 'pro-yearly', name: 'Pro — 12 months', months: 12, storageMb: 1024, tripsPerMonth: null, product: product('com.nestiy.smartholiday.pro.12months', r'S$99.98', 99.98)),
    ]);
    available.value = true;
  }
}

void main() {
  late Directory tmp;
  late FakeSite site;
  late TripRepository repo;
  late int tokyo;

  final example = (((jsonDecode(File('test/fixtures/checklist_expected.json').readAsStringSync()) as Map)['example'] as Map)['plan'] as Map).cast<String, dynamic>();

  setUpAll(loadFonts);

  Future<void> setUpData(bool dark) async {
    Get.reset();
    SharedPreferences.setMockInitialValues({'nestiy-theme': dark ? 'dark' : 'light'});
    await Get.put(ThemeController()).init();
    AppColors.dark = dark;
    tmp = await Directory.systemTemp.createTemp('store');
    site = FakeSite();
    final start = DateTime.now().add(const Duration(days: 19));
    final plan = jsonDecode(jsonEncode(example)) as Map<String, dynamic>;
    plan.remove('example');
    plan['generatedAt'] = '2026-10-20T09:30:00Z';
    plan['trip']['startDate'] = '${start.year}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    tokyo = site.addTrip('7 days in Tokyo & Kyoto', plan: plan);
    site.trips[tokyo]!['checklist'] = {
      'done': {'documents:flight-tickets-e-tickets': true, 'money:two-payment-cards-kept-in-different-bags': true, 'documents:passport-for-each-traveller-2': true},
      'custom': [],
    };
    // Two trips already taken, pinned on the globe.
    const home = {'name': 'Singapore', 'lat': 1.35, 'lng': 103.82};
    for (final (title, start, days, places) in [
      ('4 days in Seoul', '2026-04-02', 4, [{'name': 'Seoul', 'country': 'South Korea', 'lat': 37.57, 'lng': 126.98}]),
      ('5 days in Bali', '2025-12-20', 5, [{'name': 'Ubud', 'country': 'Indonesia', 'lat': -8.51, 'lng': 115.26}, {'name': 'Seminyak', 'country': 'Indonesia', 'lat': -8.69, 'lng': 115.16}]),
    ]) {
      final id = site.addTrip(title);
      site.trips[id]!['visited'] = true;
      (site.trips[id]!['plan'] as Map)
        ..['places'] = places
        ..['fromPlace'] = home;
      ((site.trips[id]!['plan'] as Map)['trip'] as Map)
        ..['startDate'] = start
        ..['days'] = days;
    }
    final mei = site.addGroup(tokyo, 'Mei');
    final daniel = site.addGroup(tokyo, 'Daniel');
    site.addGroup(tokyo, 'Shared');
    site.addFile(tokyo, mei, 'Flight e-ticket SQ638', List.filled(240, 1));
    site.addFile(tokyo, mei, 'Hotel Gracery booking', List.filled(180, 1));
    site.addFile(tokyo, mei, 'Japan Rail Pass', List.filled(120, 1));
    site.addFile(tokyo, daniel, 'Flight e-ticket SQ638', List.filled(240, 1));
    final api = ApiClient();
    Get.put(api);
    final holiday = Get.put<HolidayApi>(FakeHolidayApi(site));
    final bags = Get.put<BagApi>(FakeBagApi(site));
    repo = Get.put(TripRepository(holiday: holiday, bags: bags, store: OfflineStore(Directory('${tmp.path}/offline'), await Vault.random()), tempDir: () async => tmp));
    final auth = Get.put(AuthService(api));
    auth.user.value = AppUser.fromJson({
      'id': 1,
      'email': 'mei@example.com',
      'name': 'Mei Tan',
      'plan': {'id': 'free', 'name': 'Free', 'limits': {'storageMb': 10}, 'usage': {'bytes': 3500000}},
    });
  }

  Future<void> settle(WidgetTester tester, [int rounds = 12]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  for (final (device, size, ratio, safe) in _devices) {
    Future<void> pump(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = size * ratio;
      tester.view.devicePixelRatio = ratio;
      final pad = FakeViewPadding(top: safe.top * ratio, bottom: safe.bottom * ratio);
      tester.view.padding = pad;
      tester.view.viewPadding = pad;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await repo.init();
        await repo.ensureOwner(1);
        await repo.loadTrips();
      });
      await tester.pumpWidget(GetMaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, home: home));
      await settle(tester);
    }

    Future<void> shot(WidgetTester tester, String name) async {
      await tester.runAsync(() async {
        for (final e in tester.allElements.where((e) => e.widget is Image).toList()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(GetMaterialApp), matchesGoldenFile('$_out/$device/$name.png'));
    }

    group(device, () {
      tearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      testWidgets('explore', (tester) async {
        await tester.runAsync(() => setUpData(false));
        await pump(tester, const HomeShell(userId: 1));
        await shot(tester, '01-explore');
      });

      testWidgets('trip, days and flights', (tester) async {
        await tester.runAsync(() => setUpData(false));
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        await shot(tester, '02-trip');
        await tester.tap(find.text('Days'));
        await tester.pump();
        await shot(tester, '03-days');
        await tester.tap(find.text('Flights'));
        await tester.pump();
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -520));
        await tester.pump();
        await shot(tester, '04-flights');
      });

      testWidgets('checklist', (tester) async {
        await tester.runAsync(() => setUpData(false));
        await pump(tester, ChecklistPage(tripId: tokyo, title: 'Tokyo'));
        await shot(tester, '05-checklist');
      });

      testWidgets('travel bag', (tester) async {
        await tester.runAsync(() => setUpData(false));
        await pump(tester, BagPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        await tester.tap(find.textContaining('Mei ·', findRichText: true));
        await settle(tester);
        await tester.pumpAndSettle();
        await shot(tester, '06-travel-bag');
      });

      testWidgets('my trips offline', (tester) async {
        await tester.runAsync(() => setUpData(false));
        await tester.runAsync(() => repo.makeOffline(tokyo));
        await pump(tester, const HomeShell(userId: 1));
        await tester.tap(find.text('Trips').last);
        await tester.pump();
        await settle(tester);
        await shot(tester, '07-my-trips');
      });

      testWidgets('globe', (tester) async {
        await tester.runAsync(() => setUpData(false));
        await pump(tester, const HomeShell(userId: 1));
        await tester.tap(find.text('Globe').last);
        await tester.pump();
        await settle(tester);
        await shot(tester, '08-globe');
      });

      testWidgets('get pro', (tester) async {
        await tester.runAsync(() => setUpData(false));
        StoreService.supported = true;
        addTearDown(() => StoreService.supported = false);
        Get.put<StoreService>(_Store(Get.find<ApiClient>(), Get.find<AuthService>()));
        await pump(tester, const UpgradePage());
        await shot(tester, '09-pro');
      });

      testWidgets('dark explore', (tester) async {
        await tester.runAsync(() => setUpData(true));
        await pump(tester, const HomeShell(userId: 1));
        await shot(tester, '10-dark');
      });
    }, skip: _out.isEmpty);
  }
}
