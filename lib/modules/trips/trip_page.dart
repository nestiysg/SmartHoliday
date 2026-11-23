import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../getthere/get_there_page.dart';
import '../../offline/trip_repository.dart';
import '../../trips/models.dart';
import '../../trips/trip_pdf.dart';
import '../../trips/trip_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/fx_strip.dart';
import '../../widgets/offline_toggle.dart';
import '../bag/bag_page.dart';
import '../checklist/checklist_page.dart';
import 'day_page.dart';
import 'shots_page.dart';

/// One trip: the offline / online switch on top, then the plan in tabs.
class TripPage extends StatefulWidget {
  const TripPage({super.key, required this.tripId, required this.title});
  final int tripId;
  final String title;

  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> {
  final _repo = Get.find<TripRepository>();
  Trip? _trip;
  String? _error;
  bool _offlineError = false;
  int _tab = 0;
  late final Worker _watch;

  /// Days Nestiy is rewriting right now ("Update trip").
  final _updating = <int>{};

  static const _tabs = ['Overview', 'Days', 'Flights', 'Hotels', 'Visa', 'Costs'];

  @override
  void initState() {
    super.initState();
    _load();
    // A kept trip is refreshed from the website in the background; show it when it lands.
    _watch = ever(_repo.revision, (_) => _load(quiet: true));
    if (_repo.isOffline(widget.tripId)) unawaited(_repo.refreshOfflineTrip(widget.tripId).catchError((_) {}));
  }

  @override
  void dispose() {
    _watch.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _error = null);
    try {
      final t = await _repo.trip(widget.tripId);
      if (mounted) setState(() => _trip = t);
    } on TripException catch (e) {
      if (mounted && !quiet) {
        setState(() {
          _error = e.message;
          _offlineError = e.offline;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _trip;
    return Scaffold(
      body: t == null
          ? SafeArea(
              child: Column(
                children: [
                  Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.all(12), child: RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: Get.back))),
                  Expanded(
                    child: _error == null
                        ? const NestiyMessage(pose: NestiyPose.thinking, title: 'Nestiy is opening your trip…')
                        : NestiyMessage(pose: _offlineError ? NestiyPose.sleeping : NestiyPose.oops, title: _offlineError ? 'This trip needs internet' : 'Something went wrong', text: _error, action: 'Try again', onAction: _load),
                  ),
                ],
              ),
            )
          : _body(t),
    );
  }

  Widget _body(Trip t) {
    final p = t.plan;
    return RefreshIndicator(
      onRefresh: () async {
        if (_repo.isOffline(t.id)) await _repo.refreshOfflineTrip(t.id);
        await _load(quiet: true);
      },
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _header(t)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                children: [
                  OfflineToggle(tripId: t.id, title: t.title),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _bigButton(Icons.checklist_rounded, 'Checklist', AppColors.mint, AppColors.mintText, () => Get.to(() => ChecklistPage(tripId: t.id, title: t.title)))),
                      const SizedBox(width: 10),
                      Expanded(child: _bigButton(Icons.luggage_rounded, 'Travel Bag', AppColors.lavender, AppColors.lavenderText, () => Get.to(() => BagPage(tripId: t.id, title: t.title)))),
                    ],
                  ),
                  // On the trip: how to get to a place from where you are (walk, public transport, taxi).
                  if (!p.removed && !p.example) ...[
                    const SizedBox(height: 10),
                    _bigButton(Icons.directions_rounded, 'Get there', AppColors.skyTint, AppColors.skyText, () => Get.to(() => GetTherePage(plan: p, title: t.title))),
                  ],
                  // today's rate of the traveller's home currency against the trip's currencies
                  if (!p.removed && !p.example) ...[const SizedBox(height: 10), FxStrip(tripId: t.id)],
                  if (!p.removed) ...[const SizedBox(height: 14), _budget(p)],
                ],
              ),
            ),
          ),
          // the trip's theme, on top of the itinerary: choosing another plans the days again
          if (!p.removed && !p.example) SliverToBoxAdapter(child: _themeBar(t)),
          if (!p.removed)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 58,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                  children: [
                    for (var i = 0; i < _tabs.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(_tabs[i]),
                          selected: _tab == i,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _tab = i),
                          labelStyle: body(14, color: _tab == i ? AppColors.onPrimary : AppColors.ink, weight: FontWeight.w800),
                          selectedColor: AppColors.primary,
                          backgroundColor: AppColors.card,
                          side: BorderSide(color: _tab == i ? AppColors.primary : AppColors.line, width: 1.5),
                          shape: const StadiumBorder(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
            sliver: SliverList.list(children: p.removed ? [_removedNote()] : _section(p)),
          ),
        ],
      ),
    );
  }

  Widget _header(Trip t) {
    final p = t.plan;
    final trip = p.trip;
    final start = DateTime.tryParse(asText(trip['startDate']));
    final days = asNum(trip['days'])?.toInt();
    final adults = asNum(trip['adults'])?.toInt() ?? 0, kids = asNum(trip['children'])?.toInt() ?? 0;
    final when = start == null ? 'Any dates' : '${DateFormat('d MMM').format(start)}${days != null ? ' – ${DateFormat('d MMM').format(start.add(Duration(days: days - 1)))}' : ''}';
    final who = '$adults adult${adults == 1 ? '' : 's'}${kids > 0 ? ', $kids child${kids == 1 ? '' : 'ren'}' : ''}';
    return Container(
      decoration: BoxDecoration(color: AppColors.sky, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32))),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
          child: Column(
            children: [
              Row(
                children: [
                  RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: Get.back),
                  const Spacer(),
                  if (!p.removed) ...[RoundButton(icon: Icons.picture_as_pdf_outlined, tooltip: 'Download PDF', onPressed: () => _pdf(t)), const SizedBox(width: 8)],
                  RoundButton(icon: Icons.open_in_new_rounded, tooltip: 'Open on nestiy.com', onPressed: () => launchUrl(Uri.parse(AppConfig.webHolidayUrl), mode: LaunchMode.externalApplication)),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    icon: const Icon(Icons.more_horiz_rounded),
                    style: IconButton.styleFrom(backgroundColor: AppColors.card, fixedSize: const Size(46, 46)),
                    onSelected: (v) => v == 'visited' ? _toggleVisited(t) : _delete(t),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'visited', child: Text(t.visited ? 'Mark as not visited' : 'I went on this trip')),
                      PopupMenuItem(value: 'delete', child: Text('Delete trip', style: TextStyle(color: AppColors.danger))),
                    ],
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: '${t.title} '),
                                if (!p.removed)
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: _EditButton(tooltip: 'Rename this trip', onPressed: () => _rename(t)),
                                  ),
                              ],
                            ),
                            style: heading(25),
                          ),
                          const SizedBox(height: 6),
                          Text('$when · $who · ${asText(trip['class']).isEmpty ? 'Middle' : trip['class']}', style: body(14, color: AppColors.muted)),
                        ],
                      ),
                    ),
                  ),
                  const Nestiy(NestiyPose.celebrate, size: 116),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bigButton(IconData icon, String label, Color bg, Color fg, VoidCallback onTap) => Material(
    color: bg,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: SizedBox(
        height: 54,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Icon(icon, color: fg), const SizedBox(width: 8), Text(label, style: heading(15, color: fg))],
        ),
      ),
    ),
  );

  Widget _budget(PlanView p) {
    final b = p.budget;
    final total = asNum(b['estimatedTotal']);
    if (total == null) return const SizedBox.shrink();
    final given = asNum(b['given']);
    final low = asNum(b['low']), high = asNum(b['high']);
    final status = asText(b['status']);
    final (label, fg, bg) = switch (status) {
      'over' => ('Over budget', AppColors.danger, AppColors.errorFill),
      'tight' => ('Fits, but tight', AppColors.accent, AppColors.peach),
      'within' => ('Within budget', AppColors.mintText, AppColors.mint),
      _ => ('Estimate', AppColors.skyText, AppColors.skyTint),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Likely total', style: body(13, color: AppColors.muted, weight: FontWeight.w800))),
              if (given != null) Tag(label, color: fg, background: bg),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              Text(priceRange(p.currency, total, low, high), style: heading(28)),
              Text(
                ['Typical ${money(p.currency, total)}', if (given != null) 'your budget ${money(p.currency, given)}'].join(' · '),
                style: body(13, color: AppColors.muted),
              ),
            ],
          ),
          if (given != null && given > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: (total / given).clamp(0, 1).toDouble(), minHeight: 10, color: status == 'over' ? AppColors.danger : status == 'tight' ? const Color(0xFFEA580C) : AppColors.primary),
            ),
          ],
          if (asText(b['note']).isNotEmpty) ...[const SizedBox(height: 10), Text(asText(b['note']), style: body(13, color: AppColors.muted, weight: FontWeight.w600))],
        ],
      ),
    );
  }

  List<Widget> _section(PlanView p) => switch (_tab) {
    0 => _overview(p),
    1 => _days(p),
    2 => _flights(p),
    3 => _hotels(p),
    4 => _visa(p),
    _ => _costs(p),
  };

  List<Widget> _overview(PlanView p) => [
    if (p.summary.isNotEmpty) AppCard(child: Text(p.summary, style: body(15, weight: FontWeight.w600))),
    for (final o in p.options)
      _item(
        icon: Icons.savings_outlined,
        tint: AppColors.peach,
        color: AppColors.roof,
        title: asText(o['label']),
        lines: [if (asNum(o['total']) != null) priceRange(p.currency, asNum(o['total'])!), asText(o['description']), ...asStrings(o['changes']).map((c) => '• $c')],
      ),
    for (final e in asMaps(p.json['events']))
      _item(
        icon: Icons.celebration_outlined,
        tint: AppColors.lavender,
        color: AppColors.wing,
        title: asText(e['name']),
        lines: [[asText(e['date']), asText(e['city'])].where((s) => s.isNotEmpty).join(' · '), asText(e['why'])],
        action: _getThere(p, asText(e['name'])),
      ),
    if (p.extraDestinations.isNotEmpty) _subtitle('Popular places nearby'),
    for (final x in p.extraDestinations)
      _item(icon: Icons.place_outlined, tint: AppColors.mint, color: AppColors.mintText, title: asText(x['name']), lines: [asText(x['why']), asText(x['howToAdd'])], action: _getThere(p, asText(x['name']))),
    if (p.tips.isNotEmpty) _subtitle('Tips'),
    for (final t in p.tips) _item(icon: Icons.lightbulb_outline_rounded, tint: AppColors.skyTint, color: AppColors.chimney, title: asText(t['title']), lines: [asText(t['text'])]),
    if (p.assumptions.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Assumed: ${p.assumptions.join(' · ')}', style: body(12.5, color: AppColors.muted))),
  ];

  List<Widget> _days(PlanView p) => [
    if (p.itinerary.isEmpty) _empty('No day-by-day plan in this trip.'),
    for (final d in p.itinerary) _day(d),
  ].expand((w) => [w, const SizedBox(height: 10)]).toList();

  /// A day of the plan, with a pencil to change its title and, once changed, "Update trip"
  /// (as on the website).
  Widget _day(Map<String, dynamic> d) {
    final day = asNum(d['day'])?.toInt() ?? 0;
    final edited = d['edited'] == true;
    final updating = _updating.contains(day);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: edited ? Border.all(color: AppColors.roof, width: 1.5) : null,
      ),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
        onTap: () => _openDay(day),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('DAY $day', style: body(12, color: AppColors.accent, weight: FontWeight.w900)),
                if (asText(d['city']).isNotEmpty) Text('  ·  ${asText(d['city'])}', style: body(12, color: AppColors.skyText, weight: FontWeight.w900)),
                const Spacer(),
                if (edited)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: body(13, weight: FontWeight.w900),
                    ),
                    onPressed: updating ? null : () => _updateDay(day),
                    icon: updating
                        ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.muted))
                        : const Icon(Icons.autorenew_rounded, size: 17),
                    label: Text(updating ? 'Updating…' : 'Update trip'),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${asText(d['title'])} '),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: _EditButton(tooltip: 'Change the title of day $day', onPressed: updating ? null : () => _editDay(day, asText(d['title']))),
                  ),
                ],
              ),
              style: heading(17),
            ),
            if (edited)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  updating ? 'Nestiy is rewriting this day for “${asText(d['title'])}”…' : 'You changed this day. Press Update trip and Nestiy rewrites its plan for “${asText(d['title'])}”.',
                  style: body(12.5, color: AppColors.accent, weight: FontWeight.w700),
                ),
              ),
            for (final (k, label, color) in [('morning', 'Morning', AppColors.glow), ('afternoon', 'Afternoon', AppColors.roof), ('evening', 'Evening', AppColors.wing)])
              if (asText(d[k]).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 5, right: 10), decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: '$label · ', style: body(13.5, weight: FontWeight.w900)),
                              TextSpan(text: asText(d[k]), style: body(13.5, color: AppColors.muted, weight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            if (asText(d['tip']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Tip: ${asText(d['tip'])}', style: body(13, color: AppColors.accent))),
            if (!(_trip?.plan.example ?? true)) _dayEssentials(d, day),
          ],
        ),
      ),
    );
  }

  /// Tonight's stay and the day's tickets, at a glance; the day page has the rest.
  Widget _dayEssentials(Map<String, dynamic> d, int day) {
    final stay = DayStay.of(d);
    final n = dayDocs(d).length;
    Widget chip(IconData icon, String text, bool set) => Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
      decoration: BoxDecoration(color: set ? AppColors.lavender : AppColors.soft, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: set ? AppColors.lavenderText : AppColors.muted),
          const SizedBox(width: 5),
          Flexible(child: Text(text, overflow: TextOverflow.ellipsis, style: body(12.5, color: set ? AppColors.lavenderText : AppColors.muted, weight: FontWeight.w800))),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                chip(stay?.kind == 'home' ? Icons.home_rounded : Icons.hotel_rounded, stay?.name ?? 'Add where you stay', stay != null),
                chip(Icons.confirmation_number_outlined, n == 0 ? 'Add tickets' : (n == 1 ? '1 ticket or document' : '$n tickets and documents'), n > 0),
                // "Nestiy's shot": the day's popular photo spots and how to take the shot
                Material(
                  color: AppColors.peach,
                  borderRadius: BorderRadius.circular(99),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => _openShots(day),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.photo_camera_rounded, size: 16, color: AppColors.roof),
                          const SizedBox(width: 5),
                          Text('Nestiy’s shot', style: body(12.5, color: AppColors.roof, weight: FontWeight.w900)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Text('Open', style: body(13, color: AppColors.accent, weight: FontWeight.w900)),
          Icon(Icons.chevron_right_rounded, color: AppColors.accent, size: 20),
        ],
      ),
    );
  }

  /// "Trip theme": family, bachelor, solo, adventure… or the traveller's own words (website 112).
  /// The places, food and things to do of every day fit it (website 90).
  Widget _themeBar(Trip t) {
    final raw = t.plan.trip['theme'];
    final current = TripTheme.of(raw);
    final own = current == null ? TripTheme.labelOf(raw) : '';
    Widget chip({Key? key, required IconData icon, required String label, required bool selected, required VoidCallback? onTap}) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        key: key,
        avatar: Icon(icon, size: 18, color: selected ? AppColors.mintText : AppColors.muted),
        label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 220), child: Text(label, overflow: TextOverflow.ellipsis)),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap?.call(),
        labelStyle: body(13.5, color: selected ? AppColors.mintText : AppColors.ink, weight: FontWeight.w800),
        selectedColor: AppColors.mint,
        backgroundColor: AppColors.card,
        side: BorderSide(color: selected ? AppColors.mintText : AppColors.line, width: 1.5),
        shape: const StadiumBorder(),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Trip theme', style: body(13, color: AppColors.muted, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: ListView(
              key: const Key('trip-themes'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 16),
              children: [
                if (own.isNotEmpty) chip(icon: Icons.auto_awesome_rounded, label: own, selected: true, onTap: () => _ownTheme(t, own)),
                for (final th in TripTheme.values)
                  chip(icon: th.icon, label: th.label, selected: current == th, onTap: current == th ? null : () => _retheme(t, th.id, th.label)),
                chip(key: const Key('own-theme'), icon: Icons.edit_rounded, label: 'Your own…', selected: false, onTap: () => _ownTheme(t, own)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Lets people type their own theme ("street food and night markets"); Nestiy designs the days
  /// around it (website 112, with Gemini).
  Future<void> _ownTheme(Trip t, String current) async {
    final v = await textInputDialog('Your trip theme', initial: current, label: 'Theme', hint: 'e.g. street food and night markets', action: 'Plan again', maxLength: TripTheme.ownMaxLength);
    final theme = v?.trim() ?? '';
    if (theme.isEmpty || theme == current) return;
    await _retheme(t, theme, theme, ask: false);
  }

  Future<void> _retheme(Trip t, String theme, String label, {bool ask = true}) async {
    final name = label.toLowerCase();
    if (ask) {
      final ok = await confirmDialog(
        'Make it a $name trip?',
        'Nestiy plans each day again: the places to visit, things to do and food will fit $name. Your dates, cities, flights, hotels, stays and tickets stay as they are. It takes a minute or two.',
        confirm: 'Plan again',
        danger: false,
      );
      if (!ok) return;
    }
    try {
      final saved = await busy(() => Get.find<TripRepository>().retheme(t.id, theme), label: 'Nestiy is planning your $name trip…');
      if (mounted) setState(() => _trip = saved);
      showMessage('Your days are planned for $name.');
    } on TripException catch (e) {
      showMessage(e.message, error: true);
    }
  }

  void _openShots(int day) {
    final t = _trip;
    if (t == null || t.plan.example) return;
    Get.to(() => ShotsPage(tripId: t.id, day: day, plan: t.plan));
  }

  Future<void> _openDay(int day) async {
    final t = _trip;
    if (t == null || t.plan.example) return;
    await Get.to(() => DayPage(tripId: t.id, day: day, title: t.title));
    await _load(quiet: true);
  }

  Future<void> _rename(Trip t) async {
    final v = await textInputDialog('Rename this trip', initial: t.title, label: 'Trip name', maxLength: 160);
    if (v == null || v.isEmpty || v == t.title) return;
    try {
      final saved = await _repo.renameTrip(t.id, v);
      if (mounted) setState(() => _trip = saved);
    } on TripException catch (e) {
      showMessage(e.offline ? 'Connect to the internet to rename this trip, or make it available offline.' : e.message, error: true);
    }
  }

  Future<void> _editDay(int day, String title) async {
    final v = await textInputDialog('Change day $day', initial: title, label: 'What do you want to do this day?', maxLength: 120);
    if (v == null || v.isEmpty || v == title) return;
    try {
      final saved = await _repo.editDayTitle(widget.tripId, day, v);
      if (mounted) setState(() => _trip = saved);
    } on TripException catch (e) {
      showMessage(e.offline ? 'Connect to the internet to change this trip, or make it available offline.' : e.message, error: true);
    }
  }

  Future<void> _updateDay(int day) async {
    setState(() => _updating.add(day));
    try {
      final saved = await _repo.updateDay(widget.tripId, day);
      if (mounted) setState(() => _trip = saved);
      showMessage('Day $day is updated.');
    } on TripException catch (e) {
      showMessage(e.offline && !_repo.isOffline(widget.tripId) ? 'Updating a day needs internet.' : e.message, error: true);
    } finally {
      if (mounted) setState(() => _updating.remove(day));
    }
  }

  List<Widget> _flights(PlanView p) => [
    if (p.groundedRemoved) _empty('Flight suggestions are removed 6 months after a plan is made. Plan this trip again for current flights.'),
    if (p.flights.isNotEmpty) _asOf(p, 'Fares (per person, return, with taxes)'),
    for (final (i, f) in p.flights.indexed)
      _item(
        icon: Icons.flight_rounded,
        tint: AppColors.skyTint,
        color: AppColors.chimney,
        title: '${i == 0 ? 'Our pick · ' : ''}${asText(f['airline'])}',
        lines: [
          [asText(f['route']), asText(f['stops']), asText(f['duration']), asText(f['cabin'])].where((s) => s.isNotEmpty).join(' · '),
          asText(f['why']),
          if (asNum(f['pricePerPerson']) ?? asNum(f['priceLow']) case final typ?) '${priceRange(p.currency, typ, asNum(f['priceLow']), asNum(f['priceHigh']))} per person, return · typical ${money(p.currency, typ)}',
          if (asNum(f['total']) case final all? when all > 0) 'All travellers ${priceRange(p.currency, all, asNum(f['totalLow']), asNum(f['totalHigh']))}',
          _seenOn(f, p),
        ],
        action: p.example ? null : _liveLink('Check live price on Google Flights', flightLink(f, p)),
      ),
    if (p.flights.isNotEmpty) Text('Fares are estimates for your dates. Check today’s price before you book.', style: body(12.5, color: AppColors.muted)),
  ];

  List<Widget> _hotels(PlanView p) => [
    if (p.groundedRemoved) _empty('Hotel suggestions are removed 6 months after a plan is made. Plan this trip again for current hotels.'),
    if (p.hotels.isNotEmpty) _asOf(p, 'Room rates (with taxes)'),
    for (final h in p.hotels)
      _item(
        icon: Icons.hotel_rounded,
        tint: AppColors.lavender,
        color: AppColors.wing,
        title: asText(h['name']),
        lines: [
          [if (asNum(h['stars']) != null) '${h['stars']}-star', asText(h['area']), asText(h['city'])].where((s) => s.isNotEmpty).join(' · '),
          [asText(h['rating']), if (asNum(h['reviews']) != null) '${NumberFormat.decimalPattern().format(h['reviews'])} reviews'].where((s) => s.isNotEmpty).join(' · '),
          asText(h['why']),
          if (asNum(h['pricePerNight']) ?? asNum(h['nightLow']) case final typ?) '${priceRange(p.currency, typ, asNum(h['nightLow']), asNum(h['nightHigh']))} per night · typical ${money(p.currency, typ)}',
          if (asNum(h['total']) case final stay? when stay > 0) 'Stay ${priceRange(p.currency, stay, asNum(h['totalLow']), asNum(h['totalHigh']))}${asText(h['nights']).isNotEmpty ? ' · ${asText(h['nights'])} nights' : ''}',
          _seenOn(h, p),
        ],
        action: p.example
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _liveLink(
                    'Check live price on Google Hotels',
                    hotelLink(h, p),
                    _stayDates(h),
                  ),
                  ?_getThere(p, asText(h['name'])),
                ],
              ),
      ),
  ];

  List<Widget> _visa(PlanView p) => [
    for (final v in p.visa)
      _item(
        icon: Icons.verified_user_outlined,
        tint: AppColors.mint,
        color: AppColors.mintText,
        title: '${asText(v['country'])}: ${asText(v['requirement'])}',
        lines: [
          [asText(v['stay']), asText(v['cost']), asText(v['processing'])].where((s) => s.isNotEmpty && s != 'None').join(' · '),
          asText(v['notes']),
          ...asStrings(v['otherEntry']).map((e) => '• $e'),
          if (asText(v['sourceName']).isNotEmpty) 'Source: ${asText(v['sourceName'])}${asText(v['checkedOn']).isNotEmpty ? ', checked ${asText(v['checkedOn'])}' : ''}',
        ],
        onTap: asText(v['sourceUrl']).startsWith('https://') ? () => launchUrl(Uri.parse(asText(v['sourceUrl'])), mode: LaunchMode.externalApplication) : null,
      ),
    Text('Entry rules can change. Always check the official source before you travel.', style: body(12.5, color: AppColors.muted)),
  ];

  List<Widget> _costs(PlanView p) {
    final food = p.food;
    return [
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          children: [
            for (final c in p.costs)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(child: Text(asText(c['category']), style: body(15))),
                    Text(
                      priceRange(p.currency, asNum(c['amount']) ?? asNum(c['low']) ?? 0, asNum(c['low']), asNum(c['high'])),
                      style: heading(15, weight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            if (asNum(p.budget['estimatedTotal']) case final total? when p.costs.isNotEmpty) ...[
              Divider(color: AppColors.line, height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(child: Text('Likely total', style: heading(15))),
                    Text(priceRange(p.currency, total, asNum(p.budget['low']), asNum(p.budget['high'])), style: heading(15)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      if (p.transport.isNotEmpty) _subtitle('Getting around'),
      for (final t in p.transport)
        _item(
          icon: Icons.train_outlined,
          tint: AppColors.skyTint,
          color: AppColors.chimney,
          title: asText(t['item']),
          lines: [asText(t['detail']), if (asNum(t['cost']) case final c? when c > 0) priceRange(p.currency, c)],
        ),
      if (food.isNotEmpty) _subtitle('Food'),
      if (food.isNotEmpty)
        _item(
          icon: Icons.ramen_dining_outlined,
          tint: AppColors.peach,
          color: AppColors.roof,
          title: 'Try: ${asStrings(food['dishes']).join(', ')}',
          lines: [
            if (asNum(food['dailyPerPerson']) != null) '${priceRange(p.currency, asNum(food['dailyPerPerson'])!)} a day per person',
            for (final pl in asMaps(food['places'])) '${asText(pl['name'])} (${asText(pl['city'])}): ${asText(pl['type'])}',
          ],
        ),
    ];
  }

  /// "Get there" under a place of the trip: the ways to get there from where you are.
  Widget? _getThere(PlanView p, String name) {
    if (p.example || name.trim().isEmpty) return null;
    final d = tripDestinations(p).where((d) => d.name == name).firstOrNull ?? Destination(name);
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), visualDensity: VisualDensity.compact),
        onPressed: () => showGetThere(d, p),
        icon: const Icon(Icons.directions_rounded, size: 18),
        label: const Text('Get there'),
      ),
    );
  }

  Widget _subtitle(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 16, 4, 8), child: Text(t, style: heading(18)));

  Widget _empty(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(t, style: body(14, color: AppColors.muted)));

  Widget _removedNote() => AppCard(
    child: Column(
      children: [
        const Nestiy(NestiyPose.sleeping, size: 110),
        Text(
          'The plan of this trip was removed 6 months after it was made (flight and hotel research may only be kept that long). Its checklist and Travel Bag are still here.',
          textAlign: TextAlign.center,
          style: body(14, color: AppColors.muted),
        ),
      ],
    ),
  );

  /// When the prices were searched: every fare and room rate is an estimate as of then.
  Widget _asOf(PlanView p, String what) {
    final at = p.generatedAt;
    if (p.example || at == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        color: AppColors.skyTint,
        shadow: false,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.schedule_rounded, size: 20, color: AppColors.skyText),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Prices searched on '),
                    TextSpan(text: DateFormat('d MMM y, h:mm a').format(at), style: const TextStyle(fontWeight: FontWeight.w900)),
                    TextSpan(text: '. $what are estimates based on that day for your dates, not live prices. Check the live price before you book.'),
                  ],
                ),
                style: body(13, color: AppColors.skyText, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Where an estimate came from: a price page the search found, or the AI's own estimate.
  String _seenOn(Map<String, dynamic> x, PlanView p) {
    if (p.example) return '';
    final site = asText(x['priceSeenOn']);
    return site.isNotEmpty ? '✓ Price seen on $site for your dates' : 'AI estimate (no price page found for your dates)';
  }

  /// "On Google, choose 15 Mar – 18 Mar": Google Hotels keeps the dates in its own format, so the
  /// traveller picks them there (as on the website).
  String? _stayDates(Map<String, dynamic> h) {
    final cin = DateTime.tryParse(asText(h['checkIn'])), cout = DateTime.tryParse(asText(h['checkOut']));
    if (cin == null || cout == null) return null;
    return 'On Google, choose ${DateFormat('d MMM').format(cin)} – ${DateFormat('d MMM').format(cout)}';
  }

  /// "Check live price on Google Flights": opens Google's own page in the browser.
  Widget _liveLink(String label, String url, [String? hint]) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 34), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.open_in_new_rounded, size: 17),
          label: Text(label),
        ),
        if (hint != null) Text(hint, style: body(12, color: AppColors.muted)),
      ],
    ),
  );

  Widget _item({required IconData icon, required Color tint, required Color color, required String title, required List<String> lines, VoidCallback? onTap, Widget? action}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon, color: color, background: tint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: heading(15.5)),
                for (final l in lines.where((l) => l.trim().isNotEmpty)) Padding(padding: const EdgeInsets.only(top: 3), child: Text(l, style: body(13.5, color: AppColors.muted))),
                ?action,
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// The trip as it is now (with renamed and updated days, and the checklist's ticks) as a
  /// designed PDF, as the website's "Download PDF"; the share sheet saves, prints or sends it.
  /// It works offline too. The file goes in the cache folder that is cleared on every start.
  Future<void> _pdf(Trip t) async {
    try {
      final bytes = await busy(() => buildTripPdf(t), label: 'Making your PDF…');
      final dir = Directory('${(await getTemporaryDirectory()).path}/opened');
      await dir.create(recursive: true);
      final name = t.title.replaceAll(RegExp(r'[^\w\- ]+'), '').trim().replaceAll(RegExp(r'\s+'), '-').toLowerCase();
      final f = File('${dir.path}/${name.isEmpty ? 'trip-plan' : name}.pdf');
      await f.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'application/pdf')], subject: t.title));
    } catch (e) {
      showMessage('The PDF could not be made: $e', error: true);
    }
  }

  Future<void> _toggleVisited(Trip t) async {
    try {
      await _repo.setVisited(t.id, !t.visited);
      await _load(quiet: true);
    } on TripException catch (e) {
      showMessage(e.message, error: true);
    }
  }

  Future<void> _delete(Trip t) async {
    if (!await confirmDialog('Delete this trip?', '“${t.title}” and its Travel Bag will be deleted from your account, on the website too. This can’t be undone.')) return;
    try {
      await busy(() => _repo.deleteTrip(t.id), label: 'Deleting…');
      Get.back();
      showMessage('Trip deleted.');
    } on TripException catch (e) {
      showMessage(e.offline ? 'Connect to the internet to delete a trip.' : e.message, error: true);
    }
  }
}

/// The small pencil next to a title.
class _EditButton extends StatelessWidget {
  const _EditButton({required this.tooltip, required this.onPressed});
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    visualDensity: VisualDensity.compact,
    constraints: const BoxConstraints.tightFor(width: 34, height: 34),
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(backgroundColor: AppColors.soft),
    icon: Icon(Icons.edit_outlined, size: 17, color: AppColors.muted),
  );
}

final _whole = NumberFormat.decimalPattern();

String money(String currency, num n) => '${currency.isEmpty ? '' : '$currency '}${_whole.format(n.round())}';

/// A price as a range, at most 20% wide ("SGD 830–990"); see [priceBand].
String priceRange(String currency, num typical, [num? low, num? high]) {
  final (lo, hi) = priceBand(typical, low, high);
  return range(currency, lo, hi);
}

String range(String currency, num low, num high) => low.round() == high.round() ? money(currency, low) : '${money(currency, low)}–${_whole.format(high.round())}';
