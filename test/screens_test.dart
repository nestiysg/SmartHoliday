// Screen tests with sample data, in both themes. With
//
//   flutter test test/screens_test.dart --update-goldens --dart-define=SCREENSHOTS=design/app-screens
//
// they also save a picture of every screen (light and dark) into that folder.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_holiday/api/api_client.dart';
import 'package:smart_holiday/app/theme.dart';
import 'package:smart_holiday/festival/festival.dart';
import 'package:smart_holiday/models/user.dart';
import 'package:smart_holiday/modules/auth/login_page.dart';
import 'package:smart_holiday/modules/bag/bag_page.dart';
import 'package:smart_holiday/modules/checklist/checklist_page.dart';
import 'package:smart_holiday/modules/home/home_shell.dart';
import 'package:smart_holiday/modules/plan/plan_form_page.dart';
import 'package:smart_holiday/modules/plan/planning_page.dart';
import 'package:smart_holiday/modules/trips/trip_page.dart';
import 'package:smart_holiday/offline/offline_store.dart';
import 'package:smart_holiday/offline/trip_repository.dart';
import 'package:smart_holiday/offline/vault.dart';
import 'package:smart_holiday/services/auth_service.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:smart_holiday/modules/account/upgrade_page.dart';
import 'package:smart_holiday/services/holiday_api.dart';
import 'package:smart_holiday/services/plan_watcher.dart';
import 'package:smart_holiday/services/store_service.dart';
import 'package:smart_holiday/services/theme_controller.dart';

import 'support/fake_server.dart';

const _shots = String.fromEnvironment('SCREENSHOTS');

Future<void> loadFonts() async {
  final manrope = FontLoader('Manrope');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    manrope.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Manrope-$w.ttf').readAsBytesSync())));
  }
  await manrope.load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/tools/flutter';
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
}

/// The App Store with the two Pro plans (prices as Apple would show them in Singapore).
class _FakeStore extends StoreService {
  _FakeStore(super.api, super.auth);
  final bought = <String>[];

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

  @override
  Future<void> buy(ProPlan plan) async => bought.add(plan.product.id);
}

class _StatusApi extends FakeHolidayApi {
  _StatusApi(super.site);
  @override
  Future<HolidayStatus> status() async => HolidayStatus({
    'configured': true,
    'termsVersion': '2026-10-11d',
    'termsAccepted': false,
    'quota': {'used': 0, 'limit': 2},
    'currencies': ['SGD', 'USD', 'EUR'],
  });
}

void main() {
  late Directory tmp;
  late FakeSite site;
  late TripRepository repo;
  late int tokyo;

  final example = (((jsonDecode(File('test/fixtures/checklist_expected.json').readAsStringSync()) as Map)['example'] as Map)['plan'] as Map).cast<String, dynamic>();

  setUpAll(loadFonts);

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    group(theme, () {
      setUp(() async {
        Get.reset();
        SharedPreferences.setMockInitialValues({'nestiy-theme': theme});
        await Get.put(ThemeController()).init();
        AppColors.dark = dark;
        tmp = await Directory.systemTemp.createTemp('screens');
        site = FakeSite();
        final start = DateTime.now().add(const Duration(days: 19));
        final plan = jsonDecode(jsonEncode(example)) as Map<String, dynamic>;
        plan.remove('example'); // a real plan: prices searched on a day, with live-price links
        plan['generatedAt'] = '2026-10-20T09:30:00Z';
        plan['trip']['startDate'] = '${start.year}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
        tokyo = site.addTrip('7 days in Tokyo & Kyoto', plan: plan);
        site.trips[tokyo]!['checklist'] = {'done': {'documents:flight-tickets-e-tickets': true, 'money:two-payment-cards-kept-in-different-bags': true}, 'custom': []};
        final bali = site.addTrip('5 days in Bali');
        site.trips[bali]!['visited'] = true;
        final mei = site.addGroup(tokyo, 'Mei');
        final daniel = site.addGroup(tokyo, 'Daniel');
        site.addGroup(tokyo, 'Shared');
        site.addFile(tokyo, mei, 'Flight e-ticket SQ638', List.filled(240, 1));
        site.addFile(tokyo, mei, 'Hotel Gracery booking', List.filled(180, 1));
        site.addFile(tokyo, daniel, 'Flight e-ticket SQ638', List.filled(240, 1));
        final api = ApiClient();
        Get.put(api);
        final holiday = Get.put<HolidayApi>(_StatusApi(site));
        final bags = Get.put<BagApi>(FakeBagApi(site));
        repo = Get.put(TripRepository(holiday: holiday, bags: bags, store: OfflineStore(Directory('${tmp.path}/offline'), await Vault.random()), tempDir: () async => tmp));
        final auth = Get.put(AuthService(api));
        auth.user.value = AppUser.fromJson({
          'id': 1,
          'email': 'mei@example.com',
          'name': 'Mei Tan',
          'plan': {'id': 'free', 'name': 'Free', 'limits': {'storageMb': 10}, 'usage': {'bytes': 3500000}},
        });
      });

      tearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      Future<void> settleIo(WidgetTester tester) async {
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      /// Lets the phone's file reads and writes finish (they run outside the test clock).
      Future<void> settleUntil(WidgetTester tester, bool Function() done) async {
        for (var i = 0; i < 200 && !done(); i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 50));
        }
        await settleIo(tester);
      }

      Future<void> pump(WidgetTester tester, Widget home) async {
        tester.view.physicalSize = const Size(402 * 3, 874 * 3);
        tester.view.devicePixelRatio = 3;
        tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
        tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
        addTearDown(tester.view.reset);
        await tester.runAsync(() async {
          await repo.init();
          await repo.ensureOwner(1);
          await repo.loadTrips();
        });
        await tester.pumpWidget(GetMaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, home: home));
        await settleIo(tester);
      }

      Future<void> shot(WidgetTester tester, String name) async {
        if (_shots.isEmpty) return;
        await tester.runAsync(() async {
          for (final e in tester.allElements.where((e) => e.widget is Image).toList()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await tester.pump(const Duration(milliseconds: 400));
        await expectLater(find.byType(GetMaterialApp), matchesGoldenFile('$_shots/$theme/$name.png'));
      }

      testWidgets('sign in', (tester) async {
        Get.find<AuthService>().user.value = null;
        await pump(tester, const LoginPage());
        expect(find.text('My Holiday'), findsOneWidget);
        expect(find.textContaining('One Nestiy account'), findsOneWidget);
        await shot(tester, '01-sign-in');
      });

      testWidgets('explore shows the next trip', (tester) async {
        await pump(tester, const HomeShell(userId: 1));
        expect(find.textContaining('View your'), findsOneWidget);
        expect(find.text('19'), findsOneWidget);
        await shot(tester, '02-explore');
      });

      testWidgets('explore: Nestiy dressed for a festival', (tester) async {
        Get.put(FestivalService(Get.find<ApiClient>())).look.value = festivalLooks['deepavali'];
        await pump(tester, const HomeShell(userId: 1));
        expect(find.text('Happy Deepavali! 🪔'), findsOneWidget);
        await shot(tester, '13-explore-festival');
      });

      testWidgets('my trips: each trip has its offline / online button on top', (tester) async {
        await pump(tester, const HomeShell(userId: 1));
        await tester.tap(find.text('Trips').last);
        await tester.pump();
        expect(find.text('My trips'), findsOneWidget);
        expect(find.text('Online'), findsNWidgets(2));

        // Make the Tokyo trip (the older one, so the second card) available offline from its card.
        await tester.tap(find.text('Online').last);
        await settleUntil(tester, () => repo.isOffline(tokyo));
        expect(repo.isOffline(tokyo), isTrue);
        expect(find.text('Offline'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5)); // the snack bar goes
        await shot(tester, '03-my-trips');
      });

      testWidgets('trip page with the offline switch on top', (tester) async {
        await tester.runAsync(() => repo.makeOffline(tokyo));
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        expect(find.text('Available offline'), findsOneWidget);
        expect(find.textContaining('on this phone'), findsOneWidget);
        expect(find.text('Likely total'), findsOneWidget);
        await shot(tester, '04-trip');

        await tester.tap(find.text('Days'));
        await tester.pump();
        expect(find.text('DAY 1'), findsOneWidget);

        // Flights and hotels say which day the prices were searched, and link to Google's live prices.
        await tester.tap(find.text('Flights'));
        await tester.pump();
        expect(find.textContaining('Prices searched on', findRichText: true), findsOneWidget);
        expect(find.text('Check live price on Google Flights'), findsWidgets);
        expect(find.byTooltip('Download PDF'), findsOneWidget);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -520));
        await tester.pump();
        await shot(tester, '16-flights');
        await tester.tap(find.text('Hotels'));
        await tester.pump();
        expect(find.text('Check live price on Google Hotels'), findsWidgets);
      });

      testWidgets('edit the plan: rename a day, then Update trip', (tester) async {
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        expect(find.byTooltip('Rename this trip'), findsOneWidget);
        await tester.tap(find.text('Days'));
        await tester.pump();
        final page = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;
        await tester.scrollUntilVisible(find.byTooltip('Change the title of day 2'), 200, scrollable: page);
        await tester.tap(find.byTooltip('Change the title of day 2'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Mount Fuji day trip');
        await tester.tap(find.text('Save'));
        await settleUntil(tester, () => find.text('Update trip').evaluate().isNotEmpty);
        expect(find.text('Update trip'), findsOneWidget);
        expect(((site.trips[tokyo]!['plan'] as Map)['itinerary'] as List)[1]['edited'], isTrue);
        await tester.pump(const Duration(seconds: 5)); // the keyboard and dialog go
        await tester.runAsync(() => Scrollable.ensureVisible(tester.element(find.text('Update trip')), alignment: 0.3));
        await tester.pump(const Duration(milliseconds: 300));
        await shot(tester, '12-edit-day');

        await tester.tap(find.text('Update trip'));
        await settleUntil(tester, () => find.text('Update trip').evaluate().isEmpty);
        expect(find.textContaining('Morning for “Mount Fuji day trip”', findRichText: true), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      });

      testWidgets('turning a trip online asks first and frees the space', (tester) async {
        await tester.runAsync(() => repo.makeOffline(tokyo));
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(find.text('Keep this trip online only?'), findsOneWidget);
        await tester.tap(find.text('Remove from phone'));
        await settleUntil(tester, () => !repo.isOffline(tokyo));
        expect(repo.isOffline(tokyo), isFalse);
        expect(find.text('Online'), findsOneWidget);
      });

      testWidgets('checklist: same items as the website, ticks saved', (tester) async {
        await pump(tester, ChecklistPage(tripId: tokyo, title: 'Tokyo'));
        expect(find.textContaining('of'), findsWidgets);
        expect(find.text('Passport for each traveller (2)'), findsOneWidget);
        await shot(tester, '05-checklist');
        await tester.tap(find.text('Passport for each traveller (2)'));
        await tester.pump(const Duration(seconds: 1));
        await settleIo(tester);
        expect((site.trips[tokyo]!['checklist'] as Map)['done'], containsPair('documents:passport-for-each-traveller-2', true));

        // Remove an item: it goes on the website too, and can be brought back.
        await tester.tap(find.byTooltip('Remove from the list').first);
        await tester.pumpAndSettle();
        expect(find.text('Remove this item?'), findsOneWidget);
        await shot(tester, '14-remove-item');
        await tester.tap(find.text('Remove'));
        await tester.pump(const Duration(seconds: 1));
        await settleIo(tester);
        final removed = (site.trips[tokyo]!['checklist'] as Map)['removed'] as List;
        expect(removed, hasLength(1));
        await tester.pump(const Duration(seconds: 5));
        await tester.tap(find.byTooltip('Options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bring back 1 removed item'));
        await tester.pump(const Duration(seconds: 1));
        await settleIo(tester);
        expect((site.trips[tokyo]!['checklist'] as Map)['removed'], isEmpty);
      });

      testWidgets('travel bag and a group', (tester) async {
        await pump(tester, BagPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        expect(find.text('Travel Bag'), findsOneWidget);
        expect(find.textContaining('Mei ·', findRichText: true), findsOneWidget);
        await shot(tester, '06-travel-bag');
        await tester.tap(find.textContaining('Mei ·', findRichText: true));
        await settleIo(tester);
        await tester.pumpAndSettle();
        expect(find.text('Hotel Gracery booking'), findsOneWidget);
        await shot(tester, '07-bag-group');
        await tester.tap(find.text('Add'));
        await tester.pumpAndSettle();
        expect(find.text('Scan with camera'), findsOneWidget);
        await shot(tester, '08-add-to-bag');
      });

      testWidgets('get Pro with In-App Purchase', (tester) async {
        StoreService.supported = true;
        addTearDown(() => StoreService.supported = false);
        final store = Get.put<StoreService>(_FakeStore(Get.find<ApiClient>(), Get.find<AuthService>()));
        await pump(tester, const UpgradePage());
        expect(find.text('Plan every trip with Pro'), findsOneWidget);
        expect(find.text(r'S$9.98'), findsOneWidget);
        expect(find.text('Save 17%'), findsOneWidget);
        expect(find.text('Restore purchases'), findsOneWidget);
        expect(find.text('Terms of Use'), findsOneWidget);
        await shot(tester, '17-get-pro');
        await tester.tap(find.text('12 months'));
        await tester.pump();
        expect((store as _FakeStore).bought, ['com.nestiy.smartholiday.pro.12months']);
      });

      testWidgets('plan a trip', (tester) async {
        await pump(tester, PlanFormPage(preset: PlanPreset.examples.first));
        expect(find.text('Plan my trip'), findsOneWidget);
        await shot(tester, '09-plan');
        await tester.tap(find.text('Any dates'));
        await tester.pumpAndSettle();
        expect(find.text('When are you going?'), findsOneWidget);
        await shot(tester, '18-when');
        await tester.tapAt(const Offset(200, 120)); // close the sheet
        await tester.pumpAndSettle();
        // Travelling from and nationality are chosen from the country list.
        expect(find.text('Choose'), findsNWidgets(2));
        await tester.tap(find.text('Choose').last);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'Singa');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Singapore').last);
        await tester.pumpAndSettle();
        expect(find.textContaining('Singapore'), findsOneWidget);
        await tester.scrollUntilVisible(find.textContaining('2 of 2 trip plans left'), 200, scrollable: find.byType(Scrollable).first);
        expect(find.textContaining('2 of 2 trip plans left'), findsOneWidget);
      });

      testWidgets('planning: you can leave, Nestiy says when the trip is ready', (tester) async {
        final w = Get.put(PlanWatcher(Get.find<HolidayApi>(), null));
        w.progress.value = const PlanProgress(step: 2, steps: 3, finished: {1}, stage: 'Flights and hotels', busy: true);
        // an older website: the app runs the steps, so it must stay open
        await pump(tester, const PlanningPage());
        expect(find.text('Keep My Holiday open'), findsOneWidget);
        expect(find.textContaining('Nestiy will notify you'), findsNothing);
        // website 80+: the plan goes on without the app
        w.runsOnWebsite.value = true;
        await tester.pump();
        expect(find.text('1 of 3 steps done'), findsOneWidget);
        expect(find.textContaining('Nestiy will notify you when your trip is ready'), findsOneWidget);
        expect(find.text('OK, notify me when it’s ready'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNWidgets(2), reason: 'steps 2 and 3 run together');
        await shot(tester, '19-planning');
      });

      testWidgets('every tab says a plan is being made', (tester) async {
        final w = Get.put(PlanWatcher(Get.find<HolidayApi>(), null));
        await pump(tester, const HomeShell(userId: 1));
        expect(find.textContaining('Nestiy is planning your trip'), findsNothing);
        await tester.runAsync(() => w.start({'destinations': ['Japan']}));
        w.progress.value = await Get.find<HolidayApi>().job('fakejob0000000000001'); // as the next check would show
        await tester.pump();
        expect(find.text('Nestiy is planning your trip… 1 of 3 done'), findsOneWidget);
        await shot(tester, '20-planning-banner');
        await tester.runAsync(() => w.forget());
        await tester.pump();
        expect(find.textContaining('Nestiy is planning your trip'), findsNothing);
      });

      testWidgets('globe and profile', (tester) async {
        await tester.runAsync(() => repo.makeOffline(tokyo));
        await pump(tester, const HomeShell(userId: 1));
        await tester.tap(find.text('Globe').last);
        await tester.pump();
        expect(find.text('My travel globe'), findsOneWidget);
        await shot(tester, '10-globe');

        // Share my globe: the picture goes to the website for its public link, as on nestiy.com.
        await tester.tap(find.text('Share my globe'));
        await settleUntil(tester, () => find.text('Copy link').evaluate().isNotEmpty);
        expect(find.text('Copy link'), findsOneWidget);
        for (final app in ['WhatsApp', 'Facebook', 'Instagram', 'X', 'LinkedIn', 'Telegram', 'Email', 'More apps', 'Save picture']) {
          expect(find.text(app), findsOneWidget, reason: app);
        }
        expect((Get.find<HolidayApi>() as FakeHolidayApi).shared, hasLength(1));
        if (_shots.isNotEmpty) File('test/$_shots/share-picture.png').writeAsBytesSync((Get.find<HolidayApi>() as FakeHolidayApi).shared.single);
        await shot(tester, '15-share-globe');
        Get.back();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Copy link'), findsNothing);

        // A long plan name wraps instead of running off the card.
        Get.find<AuthService>().user.value = AppUser.fromJson({
          'id': 1,
          'email': 'nilankasrimal@example.com',
          'name': 'Nilanka Srimal',
          'plan': {'id': 'admin', 'name': 'Admin (no limits)', 'limits': {}, 'usage': {}},
        });
        await tester.tap(find.text('Profile').last);
        await tester.pump();
        expect(find.text('All synced with nestiy.com'), findsOneWidget);
        expect(find.textContaining('Admin (no limits)'), findsOneWidget);
        expect(find.text('TRIPS ON THIS PHONE'), findsOneWidget);
        await shot(tester, '11-profile');
      });
    });
  }
}
