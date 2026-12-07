import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../api/api_client.dart';
import '../../data/countries.dart';
import '../../services/holiday_api.dart';
import '../../widgets/common.dart';
import '../../widgets/country_picker.dart';
import '../../trips/trip_theme.dart';
import '../../widgets/limit_notice.dart';
import 'planning_page.dart';

/// A ready-made start for the form ("Japan for 2, mid-range, SGD 6,000").
class PlanPreset {
  const PlanPreset({required this.label, this.destinations = '', this.budget, this.currency, this.travelClass, this.adults, this.children = const [], this.days});
  final String label;
  final String destinations;
  final num? budget;
  final String? currency;
  final String? travelClass;
  final int? adults;
  final List<String> children;
  final int? days;

  static const examples = [
    PlanPreset(label: 'Japan for 2, SGD 6,000', destinations: 'Japan', budget: 6000, currency: 'SGD', travelClass: 'Middle', adults: 2),
    PlanPreset(label: 'Bali, luxury, 5 days', destinations: 'Bali', travelClass: 'Luxury', days: 5),
    PlanPreset(label: 'Surprise me: SGD 1,500 solo', budget: 1500, currency: 'SGD', adults: 1),
    PlanPreset(label: 'Europe with kids, 10 days', destinations: 'Europe', adults: 2, children: ['child', 'child'], days: 10),
  ];
}

const _ages = {'infant': 'Under 2', 'toddler': '2–3', 'child': '4–11', 'teen': '12–17'};

/// "Plan a trip": the same fields as the website's planner. Every field is optional.
class PlanFormPage extends StatefulWidget {
  const PlanFormPage({super.key, this.preset});
  final PlanPreset? preset;

  @override
  State<PlanFormPage> createState() => _PlanFormPageState();
}

class _PlanFormPageState extends State<PlanFormPage> {
  final _holiday = Get.find<HolidayApi>();
  final _dest = TextEditingController();
  final _budget = TextEditingController();
  // Country codes chosen from the list (the website sends the country names).
  String? _from;
  String? _nationality;
  String _currency = 'SGD';
  String _class = 'Middle';
  TripTheme? _theme;
  // a theme in the traveller's own words (website 112); used when _ownTheme is on
  bool _ownTheme = false;
  final _themeText = TextEditingController();
  int _adults = 2;
  final List<String> _kids = [];
  DateTimeRange? _dates;
  int? _days;
  bool _accept = false;
  HolidayStatus? _status;
  String? _statusError;

  @override
  void initState() {
    super.initState();
    final p = widget.preset;
    if (p != null) {
      _dest.text = p.destinations;
      if (p.budget != null) _budget.text = '${p.budget}';
      _currency = p.currency ?? _currency;
      _class = p.travelClass ?? _class;
      _adults = p.adults ?? _adults;
      _kids.addAll(p.children);
      _days = p.days;
    }
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    try {
      final s = await _holiday.status();
      if (mounted) setState(() => _status = s);
    } on ApiException catch (e) {
      if (mounted) setState(() => _statusError = e.offline ? 'You’re offline. Planning a trip needs internet.' : e.message);
    }
  }

  @override
  void dispose() {
    for (final c in [_dest, _budget, _themeText]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _inputs() {
    final budget = num.tryParse(_budget.text.replaceAll(RegExp(r'[^0-9.]'), ''));
    final f = DateFormat('yyyy-MM-dd');
    return {
      'destinations': _dest.text.split(RegExp(r'[,;\n]+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
      'budget': ?budget,
      'currency': _currency,
      'travelClass': _class,
      if (_ownTheme && _themeText.text.trim().isNotEmpty)
        'theme': _themeText.text.trim()
      else if (_theme != null)
        'theme': _theme!.id,
      'adults': _adults,
      'children': _kids.length,
      'childAges': _kids,
      'from': _from == null ? '' : countryName(_from!),
      'nationality': _nationality == null ? '' : countryName(_nationality!),
      if (_dates != null) ...{'startDate': f.format(_dates!.start), 'endDate': f.format(_dates!.end)} else if (_days != null) 'days': _days,
      if (_status != null && !_status!.termsAccepted) 'acceptTerms': _status!.termsVersion,
    };
  }

  void _submit() {
    final s = _status;
    if (s == null) {
      showMessage(_statusError ?? 'Please wait a moment…', error: _statusError != null);
      return;
    }
    if (!s.termsAccepted && !_accept) {
      showMessage('Please accept the My Holiday terms first.', error: true);
      return;
    }
    if (s.left == 0) {
      showLimitNotice(ApiException('', code: 'plan_limit', limit: AccountLimit.tripPlans));
      return;
    }
    Get.off(() => PlanningPage(inputs: _inputs(), title: _dest.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    return Scaffold(
      appBar: AppBar(title: const Text('Plan a trip'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Row(
            children: [
              const Nestiy(NestiyPose.idea, size: 84),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.skyTint, borderRadius: const BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20), bottomRight: Radius.circular(20), bottomLeft: Radius.circular(6))),
                  child: Text('Every field is optional. Tell me what you know and I’ll suggest the rest.', style: body(14)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _label('Where to?'),
          TextField(controller: _dest, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'Tokyo, Kyoto', prefixIcon: Icon(Icons.place_outlined))),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Total budget'),
                    TextField(
                      controller: _budget,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        hintText: 'Any',
                        suffixIcon: DropdownButtonHideUnderline(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: DropdownButton<String>(
                              value: _currency,
                              borderRadius: BorderRadius.circular(14),
                              items: [for (final c in s?.currencies ?? const ['SGD', 'USD', 'EUR', 'GBP', 'AUD']) DropdownMenuItem(value: c, child: Text(c, style: body(14)))],
                              onChanged: (v) => setState(() => _currency = v ?? _currency),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('When?'),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54), alignment: Alignment.centerLeft),
                      onPressed: _pickDates,
                      icon: Icon(Icons.calendar_month_outlined, color: AppColors.chimney),
                      label: Text(
                        _dates != null
                            ? '${DateFormat('d MMM').format(_dates!.start)} – ${DateFormat('d MMM').format(_dates!.end)}'
                            : _days != null
                            ? '$_days days, any dates'
                            : 'Any dates',
                        style: body(14),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _label('Travel style'),
          Row(
            children: [
              for (final (v, sub) in [('Luxury', '5-star · business'), ('Middle', '3–4 star · economy'), ('Budget', 'hostels · low-cost')])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: v == 'Budget' ? 0 : 8),
                    child: Material(
                      color: _class == v ? AppColors.peach : AppColors.card,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: _class == v ? AppColors.accent : AppColors.line, width: _class == v ? 2 : 1.5)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(() => _class = v),
                        child: SizedBox(
                          height: 60,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [Text(v, style: heading(14)), Text(sub, style: body(11, color: AppColors.muted))],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _label('Trip theme'),
          // the places, things to do and food fit it (website 90)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in TripTheme.values)
                ChoiceChip(
                  showCheckmark: false,
                  avatar: Icon(t.icon, size: 18, color: !_ownTheme && _theme == t ? Colors.white : AppColors.muted),
                  label: Text(t.label, style: body(13.5, color: !_ownTheme && _theme == t ? Colors.white : AppColors.ink, weight: FontWeight.w800)),
                  selected: !_ownTheme && _theme == t,
                  onSelected: (on) => setState(() {
                    _theme = on ? t : null;
                    _ownTheme = false;
                  }),
                ),
              ChoiceChip(
                key: const Key('own-theme'),
                showCheckmark: false,
                avatar: Icon(Icons.edit_rounded, size: 18, color: _ownTheme ? Colors.white : AppColors.muted),
                label: Text('Your own', style: body(13.5, color: _ownTheme ? Colors.white : AppColors.ink, weight: FontWeight.w800)),
                selected: _ownTheme,
                onSelected: (on) => setState(() => _ownTheme = on),
              ),
            ],
          ),
          if (_ownTheme) ...[
            const SizedBox(height: 10),
            TextField(
              key: const Key('own-theme-text'),
              controller: _themeText,
              autofocus: true,
              maxLength: TripTheme.ownMaxLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Your trip theme',
                hintText: 'e.g. street food and night markets',
                helperText: 'Nestiy designs every day around it.',
              ),
            ),
          ],
          const SizedBox(height: 12),
          AppCard(
            shadow: false,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                _stepper('Adults', '18 and over', _adults, 0, 20, (v) => setState(() => _adults = v)),
                const Divider(),
                _stepper('Children', 'We’ll ask their ages', _kids.length, 0, 20, (v) {
                  setState(() {
                    while (_kids.length < v) {
                      _kids.add('child');
                    }
                    while (_kids.length > v) {
                      _kids.removeLast();
                    }
                  });
                }),
                for (var i = 0; i < _kids.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(child: Text('Child ${i + 1}', style: body(14, color: AppColors.muted))),
                        DropdownButton<String>(
                          value: _kids[i],
                          underline: const SizedBox.shrink(),
                          items: [for (final e in _ages.entries) DropdownMenuItem(value: e.key, child: Text(e.value, style: body(14)))],
                          onChanged: (v) => setState(() => _kids[i] = v ?? _kids[i]),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _countryField('Travelling from', _from, (c) => setState(() => _from = c)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _countryField('Nationality', _nationality, (c) => setState(() => _nationality = c)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('For visa rules. Never enter passport or ID numbers.', style: body(12, color: AppColors.muted)),
          const SizedBox(height: 16),
          if (s != null && !s.termsAccepted)
            CheckboxListTile(
              value: _accept,
              onChanged: (v) => setState(() => _accept = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text.rich(
                TextSpan(
                  style: body(12.5, color: AppColors.muted),
                  children: [
                    const TextSpan(text: 'I understand plans are AI-researched estimates, not bookings, quotes or legal advice, and I accept the '),
                    TextSpan(
                      text: 'My Holiday terms',
                      style: TextStyle(color: AppColors.accent, decoration: TextDecoration.underline),
                      recognizer: TapGestureRecognizer()..onTap = () => launchUrl(Uri.parse(AppConfig.termsUrl)),
                    ),
                    const TextSpan(text: '.'),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: _submit, icon: const Icon(Icons.auto_awesome_rounded), label: const Text('Plan my trip')),
          const SizedBox(height: 8),
          if (_statusError != null) Text(_statusError!, textAlign: TextAlign.center, style: body(12.5, color: AppColors.danger)),
        ],
      ),
    );
  }

  /// A country chosen from the searchable list (as the website's drop-downs).
  Widget _countryField(String label, String? code, ValueChanged<String?> onChanged) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(label),
      OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54), alignment: Alignment.centerLeft, padding: const EdgeInsets.only(left: 14, right: 6)),
        onPressed: () async {
          final c = await pickCountry(context, current: code, title: label);
          if (c != null) onChanged(c);
        },
        child: Row(
          children: [
            Expanded(
              child: Text(
                code == null ? 'Choose' : '${countryFlag(code)}  ${countryName(code)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(14, color: code == null ? AppColors.muted : AppColors.ink),
              ),
            ),
            code == null
                ? Icon(Icons.arrow_drop_down_rounded, color: AppColors.muted)
                : IconButton(tooltip: 'Clear', visualDensity: VisualDensity.compact, icon: Icon(Icons.close_rounded, size: 18, color: AppColors.muted), onPressed: () => onChanged(null)),
          ],
        ),
      ),
    ],
  );

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(bottom: 6, left: 2), child: Text(t, style: body(13, color: AppColors.muted, weight: FontWeight.w800)));

  Widget _stepper(String title, String sub, int value, int min, int max, ValueChanged<int> onChanged) => SizedBox(
    height: 58,
    child: Row(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(title, style: heading(15, weight: FontWeight.w800)), Text(sub, style: body(12, color: AppColors.muted))],
          ),
        ),
        IconButton.outlined(tooltip: 'Fewer ${title.toLowerCase()}', onPressed: value > min ? () => onChanged(value - 1) : null, icon: const Icon(Icons.remove_rounded)),
        SizedBox(width: 34, child: Text('$value', textAlign: TextAlign.center, style: heading(17))),
        IconButton.outlined(tooltip: 'More ${title.toLowerCase()}', onPressed: value < max ? () => onChanged(value + 1) : null, icon: const Icon(Icons.add_rounded)),
      ],
    ),
  );

  Future<void> _pickDates() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final choice = await Get.bottomSheet<String>(
      backgroundColor: AppColors.card,
      SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 6), child: Text('When are you going?', style: heading(19))),
            ListTile(leading: const Icon(Icons.date_range_rounded), title: const Text('Choose exact dates'), subtitle: const Text('Real fares, hotel rates and events for those days'), onTap: () => Get.back(result: 'dates')),
            ListTile(leading: const Icon(Icons.timelapse_rounded), title: const Text('Just the number of days'), onTap: () => Get.back(result: 'days')),
            ListTile(leading: const Icon(Icons.auto_awesome_outlined), title: const Text('Any dates (Nestiy suggests)'), onTap: () => Get.back(result: 'any')),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'any') {
      setState(() {
        _dates = null;
        _days = null;
      });
    }
    if (choice == 'days') {
      final v = await textInputDialog('How many days?', initial: '${_days ?? 7}', label: 'Days (1–60)', action: 'OK', maxLength: 2);
      final n = int.tryParse(v ?? '');
      if (n != null && n >= 1 && n <= 60) {
        setState(() {
          _dates = null;
          _days = n;
        });
      }
    }
    if (choice == 'dates') {
      if (!mounted) return;
      final r = await showDateRangePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 730)), initialDateRange: _dates);
      if (r != null) {
        if (r.duration.inDays + 1 > 60) {
          showMessage('My Holiday plans trips of up to 60 days.', error: true);
          return;
        }
        setState(() {
          _dates = r;
          _days = null;
        });
      }
    }
  }
}
