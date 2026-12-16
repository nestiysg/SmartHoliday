import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import 'api/api_client.dart';
import 'app/theme.dart';
import 'festival/festival.dart';
import 'getthere/get_there_service.dart';
import 'modules/auth/login_page.dart';
import 'modules/home/home_shell.dart';
import 'offline/offline_store.dart';
import 'offline/trip_repository.dart';
import 'offline/vault.dart';
import 'services/auth_service.dart';
import 'services/fx_service.dart';
import 'services/holiday_api.dart';
import 'services/plan_watcher.dart';
import 'services/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A widget that fails to build shows a small notice instead of a grey screen.
  ErrorWidget.builder = (details) => const Material(
    color: Colors.transparent,
    child: Center(
      child: Padding(padding: EdgeInsets.all(16), child: Text('Something went wrong showing this part.', textAlign: TextAlign.center)),
    ),
  );

  await _step('theme', Get.put(ThemeController(), permanent: true).init);

  final api = ApiClient();
  Get.put(api, permanent: true);
  final holiday = Get.put(HolidayApi(api), permanent: true);
  final bags = Get.put(BagApi(api), permanent: true);
  final docs = await getApplicationSupportDirectory();
  final folder = Directory('${docs.path}/offline-trips');
  // Offline trips are encrypted with a key kept in the Keychain / Keystore. A new key (first run,
  // or the old one is gone) can't read older files, so those go; they can be downloaded again.
  final (vault, freshKey) = await Vault.fromKeychain();
  final store = OfflineStore(folder, vault);
  if (freshKey) await _step('wipe', store.wipe);
  final repo = Get.put(TripRepository(holiday: holiday, bags: bags, store: store, tempDir: getTemporaryDirectory), permanent: true);
  await _step('offline trips', repo.init);

  final auth = Get.put(AuthService(api), permanent: true);
  auth.onSignedOut = repo.wipe;
  await _step('account', auth.restore);

  // A trip plan being made: followed here and, while the app is in the background, by the
  // phone's background download, which notifies the person when the trip is ready.
  final watcher = Get.put(PlanWatcher(holiday, BackgroundWatch(api, holiday)), permanent: true);
  await _step('trip plans', watcher.init);
  auth.onSignedOut = () async {
    await repo.wipe();
    await watcher.forget();
  };

  // "Get there": the phone's location (kept on the phone) and each city's usual fares.
  Get.put<GetThereDevice>(PhoneGetThere(), permanent: true);
  Get.put(FaresService(api), permanent: true);
  // Today's exchange rates on top of a trip's itinerary.
  Get.put(FxService(holiday), permanent: true);

  // Festival Nestiy on Explore, for the account's country.
  final festival = Get.put(FestivalService(api), permanent: true);
  ever(auth.user, (u) => u == null ? null : festival.load(u.country));
  if (auth.user.value != null) unawaited(festival.load(auth.user.value!.country));

  // Send changes made offline as soon as the phone is back online.
  Connectivity().onConnectivityChanged.listen((r) => repo.connectionChanged(!r.contains(ConnectivityResult.none)));

  runApp(const MyHolidayApp());
}

/// Runs one start-up step so that it can never keep the app on its splash screen: an error or a
/// step that hangs (Android Keystore, a slow network) is logged and the app starts anyway.
Future<void> _step(String name, Future<void> Function() run) async {
  try {
    await run().timeout(const Duration(seconds: 12));
  } catch (e) {
    debugPrint('My Holiday start-up: $name: $e');
  }
}

class MyHolidayApp extends StatelessWidget {
  const MyHolidayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(title: 'My Holiday', debugShowCheckedModeBanner: false, theme: buildTheme(), home: const AuthGate());
  }
}

/// Shows the sign-in screen or the app, and switches when the person signs in or out.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthService>();
    return Obx(() {
      final u = auth.user.value;
      if (u == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (Navigator.of(context).canPop()) Navigator.of(context).popUntil((r) => r.isFirst);
        });
        return const LoginPage();
      }
      return HomeShell(key: ValueKey('user-${u.id}'), userId: u.id);
    });
  }
}
