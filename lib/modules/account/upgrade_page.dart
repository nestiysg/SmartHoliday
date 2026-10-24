import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../services/auth_service.dart';
import '../../services/store_service.dart';
import '../../widgets/common.dart';

/// Get Pro: the website's Pro plans, bought with In-App Purchase. They don't renew by themselves:
/// each purchase adds its months to the Nestiy account, on the website and in every app.
class UpgradePage extends StatefulWidget {
  const UpgradePage({super.key});

  @override
  State<UpgradePage> createState() => _UpgradePageState();
}

class _UpgradePageState extends State<UpgradePage> {
  final _store = Get.find<StoreService>();
  final _auth = Get.find<AuthService>();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await _store.load();
    } catch (e) {
      _store.error.value = 'The plans couldn’t be loaded. Check your internet and try again.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nestiy Pro')),
      body: Obx(() {
        final plan = _auth.user.value?.plan;
        final plans = _store.plans.toList();
        final busy = _store.busy.value;
        final best = plans.length > 1 ? plans.last : null;
        final monthly = plans.where((p) => p.months == 1).firstOrNull;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Row(
              children: [
                const Nestiy(NestiyPose.celebrate, size: 104),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Plan every trip with Pro', style: heading(22)),
                      const SizedBox(height: 4),
                      Text('One plan for Smart Holiday, Smart Office and nestiy.com.', style: body(14, color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
            if (plan != null && plan.paid && plan.expiresAt != null) ...[
              const SizedBox(height: 12),
              AppCard(
                color: AppColors.mint,
                shadow: false,
                child: Text(
                  'You have ${plan.name} until ${DateFormat('d MMM y').format(plan.expiresAt!)}. Buying again adds the months after that date.',
                  style: body(14, color: AppColors.mintText, weight: FontWeight.w800),
                ),
              ),
            ],
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (icon, text) in [
                    (Icons.auto_awesome_rounded, plans.firstOrNull?.tripsPerMonth == null ? 'Unlimited AI trip plans' : '${plans.first.tripsPerMonth} AI trip plans a month'),
                    (Icons.luggage_rounded, '${_storage(plans.firstOrNull?.storageMb)} for Travel Bag documents and Smart Office'),
                    (Icons.edit_note_rounded, 'Unlimited notes, designs, minutes and calendars in Smart Office'),
                    (Icons.devices_rounded, 'The same Pro account on the website and in the apps'),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          IconTile(icon, color: AppColors.accent, background: AppColors.peach, size: 38),
                          const SizedBox(width: 12),
                          Expanded(child: Text(text, style: body(14.5, weight: FontWeight.w800))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else if (!StoreService.supported)
              Text('Pro can be bought in the iPhone and iPad app, or on nestiy.com.', style: body(14, color: AppColors.muted))
            else
              for (final p in plans)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: p == best ? AppColors.peach : AppColors.card,
                    borderRadius: BorderRadius.circular(22),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: busy ? null : () => _store.buy(p),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: p == best ? AppColors.roof : AppColors.line, width: 1.5)),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(child: Text(p.months == 1 ? '1 month' : '${p.months} months', style: heading(18))),
                                      if (p == best && monthly != null && _saving(p, monthly) > 0) ...[
                                        const SizedBox(width: 8),
                                        Tag('Save ${_saving(p, monthly)}%', color: AppColors.onPrimary, background: AppColors.primary),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    p.months == 1 ? 'Pro for 1 month · doesn’t renew' : 'Pro for ${p.months} months · doesn’t renew',
                                    style: body(13, color: AppColors.muted),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(p.product.price, style: heading(20)),
                                if (p.months > 1) Text('${p.product.currencySymbol}${(p.product.rawPrice / p.months).toStringAsFixed(2)} a month', style: body(12, color: AppColors.muted)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            if (busy) const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator())),
            if (_store.error.value != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_store.error.value!, style: body(13.5, color: AppColors.danger))),
            if (!_loading && StoreService.supported && plans.isEmpty) OutlinedButton(onPressed: _load, child: const Text('Try again')),
            const SizedBox(height: 8),
            Text(
              'Payment is charged to your Apple Account when you confirm. Plans don’t renew automatically: each purchase adds its months to your Nestiy account. '
              'Pro is linked to the Nestiy account you’re signed in with${_auth.user.value != null ? ' (${_auth.user.value!.email})' : ''}.',
              style: body(12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(onPressed: () => launchUrl(Uri.parse(AppConfig.termsUrl)), child: const Text('Terms of Use')),
                TextButton(onPressed: () => launchUrl(Uri.parse(AppConfig.privacyUrl)), child: const Text('Privacy Policy')),
                if (StoreService.supported)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            await _store.restore();
                            showMessage('Your purchases are up to date.');
                          },
                    child: const Text('Restore purchases'),
                  ),
              ],
            ),
          ],
        );
      }),
    );
  }

  static String _storage(int? mb) => mb == null ? 'Unlimited storage' : (mb >= 1024 && mb % 1024 == 0 ? '${mb ~/ 1024} GB storage' : '$mb MB storage');

  static int _saving(ProPlan long, ProPlan month) {
    final full = month.product.rawPrice * long.months;
    return full <= 0 ? 0 : ((1 - long.product.rawPrice / full) * 100).round();
  }
}
