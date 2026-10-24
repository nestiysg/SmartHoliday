import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../api/api_client.dart';
import 'auth_service.dart';

/// A plan the website sells (`billing.php?action=plans`), with its App Store product.
class ProPlan {
  ProPlan({required this.id, required this.name, required this.months, required this.storageMb, required this.tripsPerMonth, required this.product});
  final String id, name;
  final int months;
  final int? storageMb, tripsPerMonth;
  final ProductDetails product;
}

/// Pro plans bought with In-App Purchase (iPhone and iPad), as Apple requires.
///
/// The products are non-renewing subscriptions, like the website's plans: each purchase adds its
/// months to the Nestiy account's plan. StoreKit gives the app a transaction signed by Apple; the
/// website checks that signature (`billing.php?action=apple`, website release 61) and extends the
/// plan, so Pro works on the website, Smart Office and every device. A transaction is finished
/// only once the website has it, so a purchase made while offline is sent when the app next runs.
class StoreService extends GetxService {
  StoreService(this.api, this.auth, [this._store]);
  final ApiClient api;
  final AuthService auth;
  final InAppPurchase? _store;
  InAppPurchase get store => _store ?? InAppPurchase.instance;

  /// Whether this phone can buy plans in the app (iPhone / iPad with the App Store).
  final available = false.obs;

  /// The plans with their App Store products (prices in the person's currency).
  final plans = <ProPlan>[].obs;

  /// Something is being bought or sent to the website.
  final busy = false.obs;
  final error = RxnString();

  String? _accountToken;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  /// The App Store is only on iPhone and iPad (Android would need Google Play Billing).
  static bool supported = Platform.isIOS;

  /// Starts listening for purchases (including ones that finished while the app was closed).
  Future<void> init() async {
    if (!supported) return;
    _sub ??= store.purchaseStream.listen(_onPurchases, onError: (Object e) => error.value = '$e');
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }

  /// Loads the plans from the website and their prices from the App Store.
  Future<void> load() async {
    error.value = null;
    if (!supported || !await store.isAvailable()) {
      available.value = false;
      return;
    }
    final res = await api.get('billing', 'plans');
    final apple = (res['apple'] as Map?)?.cast<String, dynamic>() ?? const {};
    _accountToken = apple['accountToken'] as String?;
    final products = (apple['products'] as Map?)?.cast<String, dynamic>() ?? const {};
    final byPlan = {for (final e in products.entries) '${e.value}': e.key};
    final sold = [for (final p in (res['plans'] as List? ?? const [])) (p as Map).cast<String, dynamic>()].where((p) => byPlan.containsKey(p['id'])).toList();
    final found = await store.queryProductDetails({for (final p in sold) byPlan[p['id']]!});
    final details = {for (final d in found.productDetails) d.id: d};
    plans.assignAll([
      for (final p in sold)
        if (details[byPlan[p['id']]] case final d?)
          ProPlan(
            id: p['id'] as String,
            name: p['name'] as String? ?? 'Pro',
            months: (p['months'] as num?)?.toInt() ?? 1,
            storageMb: (p['storageMb'] as num?)?.toInt(),
            tripsPerMonth: (p['tripsPerMonth'] as num?)?.toInt(),
            product: d,
          ),
    ]..sort((a, b) => a.months.compareTo(b.months)));
    available.value = plans.isNotEmpty;
    if (plans.isEmpty) error.value = 'The plans aren’t available in the App Store right now. Please try again later.';
  }

  /// Opens Apple's purchase sheet for [plan].
  Future<void> buy(ProPlan plan) async {
    error.value = null;
    busy.value = true;
    try {
      // The account token ties the purchase to this Nestiy account (appAccountToken).
      final started = await store.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: plan.product, applicationUserName: _accountToken));
      if (!started) busy.value = false;
    } catch (e) {
      busy.value = false;
      error.value = 'The purchase could not start: $e';
    }
  }

  /// Sends purchases the website hasn't got yet (e.g. made on this phone while offline).
  Future<void> restore() async {
    error.value = null;
    await store.restorePurchases(applicationUserName: _accountToken);
    await auth.refresh();
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          busy.value = true;
        case PurchaseStatus.canceled:
          busy.value = false;
          if (p.pendingCompletePurchase) await store.completePurchase(p);
        case PurchaseStatus.error:
          busy.value = false;
          error.value = p.error?.message ?? 'The purchase didn’t go through.';
          if (p.pendingCompletePurchase) await store.completePurchase(p);
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          await _deliver(p);
      }
    }
  }

  Future<void> _deliver(PurchaseDetails p) async {
    busy.value = true;
    try {
      await api.post('billing', 'apple', {'signedTransaction': p.verificationData.serverVerificationData});
      if (p.pendingCompletePurchase) await store.completePurchase(p);
      await auth.refresh();
    } on ApiException catch (e) {
      if (e.offline) {
        // Kept by the App Store: sent again the next time the app runs with internet.
        error.value = 'You’re offline. Your purchase is safe and will be added to your account when you’re back online.';
      } else {
        // The website refused it for good (e.g. it belongs to another Nestiy account).
        error.value = e.message;
        if (p.pendingCompletePurchase) await store.completePurchase(p);
      }
    } finally {
      busy.value = false;
    }
  }
}
