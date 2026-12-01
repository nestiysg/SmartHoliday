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
import 'package:smart_holiday/widgets/limit_notice.dart';
import 'package:smart_holiday/app/theme.dart';
import 'package:smart_holiday/festival/festival.dart';
import 'package:smart_holiday/getthere/get_there_service.dart';
import 'package:smart_holiday/getthere/route_options.dart';
import 'package:smart_holiday/models/user.dart';
import 'package:smart_holiday/modules/auth/login_page.dart';
import 'package:smart_holiday/modules/bag/bag_page.dart';
import 'package:smart_holiday/modules/checklist/checklist_page.dart';
import 'package:smart_holiday/modules/home/home_shell.dart';
import 'package:smart_holiday/modules/plan/plan_form_page.dart';
import 'package:smart_holiday/modules/plan/planning_page.dart';
import 'package:smart_holiday/modules/trips/shots_page.dart';
import 'package:smart_holiday/modules/trips/trip_page.dart';
import 'package:smart_holiday/offline/offline_store.dart';
import 'package:smart_holiday/offline/trip_repository.dart';
import 'package:smart_holiday/offline/vault.dart';
import 'package:smart_holiday/services/auth_service.dart';
import 'package:smart_holiday/services/fx_service.dart';
import 'package:smart_holiday/services/holiday_api.dart';
import 'package:smart_holiday/services/plan_watcher.dart';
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

/// The phone in Shinjuku, Tokyo; places are found near Asakusa.
class FakePhone implements GetThereDevice {
  bool allowed = true;
  @override
  Future<(Spot?, Whereabouts)> here() async => allowed ? (const Spot(35.6900, 139.7005), Whereabouts.ok) : (null, Whereabouts.denied);
  @override
  Future<Spot?> find(String query) async => const Spot(35.7148, 139.7967, city: 'Tokyo', country: 'Japan');
  @override
  Future<Spot> describe(double lat, double lng) async => Spot(lat, lng, city: 'Tokyo', country: 'Japan');
  @override
  Future<void> openSettings() async {}
}

/// Tokyo's fares, as the website would look them up.
class FakeFares extends FaresService {
  FakeFares() : super(ApiClient());
  @override
  Future<Fares?> fares(String city, String country) async => Fares({
    'city': 'Tokyo',
    'country': 'Japan',
    'currency': 'JPY',
    'taxi': {'start': 500, 'perKm': 400, 'minimum': 500},
    'transit': {'single': 210, 'dayPass': 800},
    'rideApps': ['GO', 'Uber'],
  });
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

/// My Holiday is the free companion of nestiy.com (App Review 3.1.3(f)): no screen sells anything,
/// names plans or prices, or points anywhere to buy. Checked on every screen these tests show.
final salesWords = RegExp(r'\b(pro|premium|upgrade\w*|subscri\w*|membership\w*|in-app)\b|\b(free|paid|your|this|my|account) plan\b|plans? left|restore purchases', caseSensitive: false);

void expectNoSalesWords(WidgetTester tester, String screen) {
  final texts = <String>[
    for (final w in tester.widgetList<Text>(find.byType(Text))) w.data ?? w.textSpan?.toPlainText() ?? '',
    for (final w in tester.widgetList<RichText>(find.byType(RichText))) w.text.toPlainText(),
  ];
  for (final t in texts) {
    expect(salesWords.hasMatch(t), isFalse, reason: '"$t" on $screen');
  }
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
        expectNoSalesWords(tester, name);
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
        expect(find.byTooltip('Download PDF'), findsOneWidget);
        await shot(tester, '04-trip');

        await tester.ensureVisible(find.text('Days'));
        await tester.pump();
        await tester.tap(find.text('Days'));
        await tester.pump();
        expect(find.text('DAY 1'), findsOneWidget);

        // Flights and hotels say which day the prices were searched, and link to Google's live prices.
        await tester.ensureVisible(find.text('Flights'));
        await tester.pump();
        await tester.tap(find.text('Flights'));
        await tester.pump();
        expect(find.textContaining('Prices searched on', findRichText: true), findsOneWidget);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -520));
        await tester.pump();
        expect(find.text('Check live price on Google Flights'), findsWidgets);
        await tester.pump();
        await shot(tester, '16-flights');
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 480)); // back up, short of the top (no pull-to-refresh)
        await tester.pump();
        await tester.ensureVisible(find.text('Hotels'));
        await tester.pump();
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 200)); // out from under the status bar
        await tester.pump();
        await tester.tap(find.widgetWithText(ChoiceChip, 'Hotels'));
        await tester.pump();
        for (var i = 0; i < 12 && find.text('Check live price on Google Hotels').evaluate().isEmpty; i++) {
          await tester.drag(find.byType(CustomScrollView), const Offset(0, -250));
          await tester.pump();
        }
        expect(find.text('Check live price on Google Hotels'), findsWidgets);
      });

      testWidgets('edit the plan: rename a day, then Update trip', (tester) async {
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        expect(find.byTooltip('Rename this trip'), findsOneWidget);
        await tester.ensureVisible(find.text('Days'));
        await tester.pump();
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

      testWidgets('plan a trip', (tester) async {
        await pump(tester, PlanFormPage(preset: PlanPreset.examples.first));
        expect(find.text('Trip theme'), findsOneWidget);
        expect(find.widgetWithText(ChoiceChip, 'Family with kids'), findsOneWidget);
        await shot(tester, '09-plan');
        await tester.tap(find.text('Any dates'));
        await tester.pumpAndSettle();
        expect(find.text('When are you going?'), findsOneWidget);
        await shot(tester, '18-when');
        await tester.tapAt(const Offset(200, 120)); // close the sheet
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Plan my trip'), 300, scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        expect(find.text('Plan my trip'), findsOneWidget);
        // Travelling from and nationality are chosen from the country list.
        expect(find.text('Choose'), findsNWidgets(2));
        await tester.tap(find.text('Choose').last);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'Singa');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Singapore').last);
        await tester.pumpAndSettle();
        expect(find.textContaining('Singapore'), findsOneWidget);
        // the account's limits aren't shown until one is reached
        expect(find.textContaining('trip plans left'), findsNothing);
        // a theme in your own words (website 112)
        await tester.ensureVisible(find.byKey(const Key('own-theme')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('own-theme')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('own-theme-text')), findsOneWidget);
        await tester.enterText(find.byKey(const Key('own-theme-text')), 'Street food and night markets');
        await tester.pumpAndSettle();
        expect(find.text('Nestiy designs every day around it.'), findsOneWidget);
      });

      testWidgets('a reached limit: which limit, and the plain-text account line', (tester) async {
        await pump(tester, PlanFormPage(preset: PlanPreset.examples.first));
        showLimitNotice(ApiException('', code: 'plan_limit', limit: AccountLimit.tripPlans));
        await tester.pumpAndSettle();
        expect(find.text('That’s all for this month'), findsOneWidget);
        expect(find.text('Manage your account at nestiy.com'), findsOneWidget);
        // plain text: not a link or a button
        expect(find.ancestor(of: find.text('Manage your account at nestiy.com'), matching: find.byType(InkWell)), findsNothing);
        expectNoSalesWords(tester, 'limit notice');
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

      testWidgets('get there: walk, public transport or taxi, then Google Maps', (tester) async {
        final phone = FakePhone();
        Get.put<GetThereDevice>(phone);
        Get.put<FaresService>(FakeFares());
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        await tester.tap(find.text('Get there').first);
        await tester.pumpAndSettle();
        expect(find.text('Where you stay'), findsOneWidget);
        expect(find.text('A place, address or station'), findsOneWidget);
        await shot(tester, '21-get-there');

        await tester.tap(find.byIcon(Icons.directions_rounded).first);
        await tester.pumpAndSettle();
        expect(find.textContaining('Walk · about'), findsOneWidget);
        expect(find.textContaining('Public transport · about'), findsOneWidget);
        expect(find.textContaining('Taxi · about'), findsOneWidget);
        expect(find.textContaining('JPY 210'), findsOneWidget);
        expect(find.text('Open in Google Maps'), findsOneWidget);
        await shot(tester, '22-get-there-ways');
        Get.back();
        await tester.pumpAndSettle();

        // No location: a short notice, and Google Maps can still show the way.
        phone.allowed = false;
        await tester.tap(find.byIcon(Icons.directions_rounded).first);
        await tester.pumpAndSettle();
        expect(find.textContaining('Allow your location'), findsOneWidget);
        expect(find.text('Open in Google Maps'), findsOneWidget);
      });

      testWidgets('a day: tonight’s stay, the way back to it, and the day’s tickets', (tester) async {
        Get.put<GetThereDevice>(FakePhone());
        Get.put<FaresService>(FakeFares());
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        await tester.ensureVisible(find.text('Days'));
        await tester.pump();
        await tester.tap(find.text('Days'));
        await tester.pump();
        expect(find.text('Add where you stay'), findsWidgets);
        await tester.tap(find.text('Open').first);
        await settleIo(tester);
        await tester.pumpAndSettle();
        expect(find.text('Tonight’s stay'), findsOneWidget);

        // Where they stay: the trip's hotels are suggested.
        await tester.tap(find.text('Add where you stay'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hotel Gracery Shinjuku').first);
        await settleIo(tester);
        await tester.pumpAndSettle();
        expect(find.text('Way back to your stay'), findsOneWidget);
        expect(((site.trips[tokyo]!['plan'] as Map)['itinerary'] as List).first['stay']['name'], 'Hotel Gracery Shinjuku');

        // The day's tickets, from the Travel Bag.
        await tester.ensureVisible(find.text('From Travel Bag'));
        await tester.tap(find.text('From Travel Bag'));
        await settleIo(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hotel Gracery booking'));
        await tester.pump();
        await tester.tap(find.text('Add to this day'));
        await settleIo(tester);
        await tester.pumpAndSettle();
        expect(find.text('Hotel Gracery booking'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5)); // the message goes
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pumpAndSettle();
        await shot(tester, '23-day');

        // The way back to the hotel from wherever they are.
        await tester.ensureVisible(find.text('Way back to your stay'));
        await tester.tap(find.text('Way back to your stay'));
        await tester.pumpAndSettle();
        expect(find.text('Get to Hotel Gracery Shinjuku'), findsOneWidget);
        expect(find.textContaining('Taxi · about'), findsOneWidget);
      });

      testWidgets('today’s exchange rate on top of the trip, and the converter', (tester) async {
        Get.put(FxService(Get.find<HolidayApi>()));
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        await settleIo(tester);
        expect(find.text('1 SGD = 112.85 JPY'), findsOneWidget);
        await shot(tester, '24-exchange-rate');
        await tester.tap(find.text('1 SGD = 112.85 JPY'));
        await tester.pumpAndSettle();
        expect(find.text('= 11,285 JPY'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '50');
        await tester.pump();
        expect(find.text('= 5,642.5 JPY'), findsOneWidget);
      });

      testWidgets('Nestiy’s shot: the day’s photo spots and how to take the shot', (tester) async {
        Get.put<GetThereDevice>(FakePhone());
        Get.put<FaresService>(FakeFares());
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        await tester.ensureVisible(find.text('Days'));
        await tester.pump();
        await tester.tap(find.text('Days'));
        await tester.pump();
        expect(find.text('Nestiy’s shot'), findsWidgets);
        await tester.tap(find.text('Nestiy’s shot').first);
        await settleIo(tester);
        await tester.pumpAndSettle();
        expect(find.byType(ShotsPage), findsOneWidget);
        expect(find.text('Kaminarimon Gate'), findsOneWidget);
        expect(find.text('See people’s photos'), findsWidgets);
        expect(find.textContaining('no one’s photos are used'), findsOneWidget);
        await shot(tester, '25-nestiys-shot');
        // seen again: kept with the day, not looked up again
        Get.back();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nestiy’s shot').first);
        await settleIo(tester);
        await tester.pumpAndSettle();
        expect((Get.find<HolidayApi>() as FakeHolidayApi).shotLookups, 1);
      });

      testWidgets('the trip’s theme on top of the itinerary plans the days again', (tester) async {
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        expect(find.text('Trip theme'), findsOneWidget);
        await tester.ensureVisible(find.text('Trip theme'));
        await tester.pump();
        await tester.dragUntilVisible(find.text('Hiking'), find.byKey(const Key('trip-themes')), const Offset(-200, 0));
        await tester.pump();
        await tester.tap(find.text('Hiking'));
        await tester.pumpAndSettle();
        expect(find.text('Make it a hiking trip?'), findsOneWidget);
        await tester.tap(find.text('Plan again'));
        await settleIo(tester);
        await tester.pumpAndSettle();
        expect(((site.trips[tokyo]!['plan'] as Map)['trip'] as Map)['theme'], 'hiking');
        final hiking = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Hiking'));
        expect(hiking.selected, isTrue);
        await tester.pump(const Duration(seconds: 5)); // the message goes
        await shot(tester, '26-trip-theme');
        await tester.ensureVisible(find.text('Days'));
        await tester.pump();
        await tester.tap(find.text('Days'));
        await tester.pump();
        expect(find.textContaining('Hiking day in Tokyo', findRichText: true), findsWidgets);
      });

      testWidgets('a trip theme in your own words plans the days around it', (tester) async {
        await pump(tester, TripPage(tripId: tokyo, title: '7 days in Tokyo & Kyoto'));
        await tester.ensureVisible(find.text('Trip theme'));
        await tester.pump();
        await tester.dragUntilVisible(find.byKey(const Key('own-theme')), find.byKey(const Key('trip-themes')), const Offset(-200, 0));
        await tester.pump();
        await tester.tap(find.byKey(const Key('own-theme')));
        await tester.pumpAndSettle();
        expect(find.text('Your trip theme'), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, 'street food and night markets');
        await tester.tap(find.text('Plan again'));
        await settleIo(tester);
        await tester.pumpAndSettle();
        expect(((site.trips[tokyo]!['plan'] as Map)['trip'] as Map)['theme'], 'street food and night markets');
        await tester.pump(const Duration(seconds: 5)); // the message goes
        await tester.dragUntilVisible(find.text('street food and night markets'), find.byKey(const Key('trip-themes')), const Offset(200, 0));
        await tester.pump();
        final own = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'street food and night markets'));
        expect(own.selected, isTrue);
        await shot(tester, '27-own-theme');
        await tester.ensureVisible(find.text('Days'));
        await tester.pump();
        await tester.tap(find.text('Days'));
        await tester.pump();
        expect(find.textContaining('Street food and night markets day in Tokyo', findRichText: true), findsWidgets);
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
        expect(find.text('Nestiy account'), findsOneWidget);
        expect(find.text('TRIPS ON THIS PHONE'), findsOneWidget);
        await shot(tester, '11-profile');
      });
    });
  }
}
