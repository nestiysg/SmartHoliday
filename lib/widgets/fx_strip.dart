import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/theme.dart';
import '../services/fx_service.dart';
import '../trips/models.dart';

/// "1 SGD = 112.85 JPY": today's rate of the traveller's home currency against each currency of
/// the trip, on top of the itinerary. Tap it to convert an amount.
class FxStrip extends StatefulWidget {
  const FxStrip({super.key, required this.tripId});
  final int tripId;

  @override
  State<FxStrip> createState() => _FxStripState();
}

class _FxStripState extends State<FxStrip> {
  TripFx? _fx;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!Get.isRegistered<FxService>()) return;
    final s = Get.find<FxService>();
    final kept = await s.kept(widget.tripId);
    if (mounted && kept != null) setState(() => _fx = kept);
    final today = await s.today(widget.tripId);
    if (mounted && today != null) setState(() => _fx = today);
  }

  @override
  Widget build(BuildContext context) {
    final fx = _fx;
    if (fx == null || fx.rates.isEmpty) return const SizedBox.shrink();
    final when = fx.updatedAt == null ? 'Today’s rate' : 'Rate of ${DateFormat('d MMM').format(fx.updatedAt!.toLocal())}';
    return Material(
      color: AppColors.mint,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => showFxConverter(fx),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              Icon(Icons.currency_exchange_rounded, color: AppColors.mintText),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final r in fx.rates) Text('1 ${fx.base} = ${rateText(r.rate)} ${r.currency}', style: heading(15.5, color: AppColors.mintText)),
                    Text('$when · tap to convert', style: body(12, color: AppColors.mintText)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.mintText),
            ],
          ),
        ),
      ),
    );
  }
}

/// A rate with sensible precision: 112.85, 0.7412, 15,432.
String rateText(double v) {
  if (v >= 1000) return NumberFormat('#,##0').format(v);
  if (v >= 1) return NumberFormat('#,##0.00').format(v);
  return NumberFormat('0.0000').format(v);
}

/// Converts an amount between the home currency and the trip's currencies.
Future<void> showFxConverter(TripFx fx) => Get.bottomSheet(
  _Converter(fx: fx),
  isScrollControlled: true,
  backgroundColor: AppColors.card,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
);

class _Converter extends StatefulWidget {
  const _Converter({required this.fx});
  final TripFx fx;

  @override
  State<_Converter> createState() => _ConverterState();
}

class _ConverterState extends State<_Converter> {
  final _amount = TextEditingController(text: '100');
  late String _from = widget.fx.base;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fx = widget.fx;
    final amount = double.tryParse(_amount.text.replaceAll(',', '')) ?? 0;
    final codes = [fx.base, for (final r in fx.rates) r.currency];
    double perBase(String c) => c == fx.base ? 1 : fx.rates.firstWhere((r) => r.currency == c).rate;
    final money = NumberFormat('#,##0.##');
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Convert', style: heading(20)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Amount'),
                  ),
                ),
                const SizedBox(width: 10),
                DropdownButton<String>(
                  value: _from,
                  items: [for (final c in codes) DropdownMenuItem(value: c, child: Text(c, style: heading(16)))],
                  onChanged: (c) => setState(() => _from = c ?? _from),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final c in codes.where((c) => c != _from))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('= ${money.format(amount / perBase(_from) * perBase(c))} $c', style: heading(18, color: AppColors.accent)),
              ),
            const SizedBox(height: 8),
            if (fx.source.isNotEmpty)
              GestureDetector(
                onTap: fx.sourceUrl.isEmpty ? null : () => launchUrl(Uri.parse(fx.sourceUrl), mode: LaunchMode.externalApplication),
                child: Text('Rates by ${fx.source}. Banks and money changers add their own fees.', style: body(12, color: AppColors.muted)),
              ),
          ],
        ),
      ),
    );
  }
}
