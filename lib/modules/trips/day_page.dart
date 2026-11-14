import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../getthere/get_there_page.dart';
import '../../offline/trip_repository.dart';
import '../../trips/models.dart';
import '../../widgets/common.dart';
import '../bag/bag_actions.dart';
import '../bag/bag_page.dart';
import 'shots_page.dart';

/// One day of the trip with everything for it in one place: the plan, where they stay that night
/// (and the way back to it from wherever they are), and the day's tickets and documents from the
/// Travel Bag. Saved with the trip (website 88), so nestiy.com shows them too.
class DayPage extends StatefulWidget {
  const DayPage({super.key, required this.tripId, required this.day, this.title = ''});
  final int tripId;
  final int day;
  final String title;

  @override
  State<DayPage> createState() => _DayPageState();
}

class _DayPageState extends State<DayPage> {
  final _repo = Get.find<TripRepository>();
  late final String _tag = 'day-${widget.tripId}-${widget.day}';
  late final BagController _bag = Get.put(BagController(widget.tripId), tag: _tag);
  late final Worker _watch;
  Trip? _trip;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _watch = ever(_repo.revision, (_) => _load());
  }

  @override
  void dispose() {
    _watch.dispose();
    Get.delete<BagController>(tag: _tag);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final t = await _repo.trip(widget.tripId);
      if (mounted) setState(() => _trip = t);
    } on TripException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Map<String, dynamic> get _day {
    final days = _trip?.plan.itinerary ?? const <Map<String, dynamic>>[];
    final i = dayIndex(days, widget.day);
    return i >= 0 ? days[i] : const {};
  }

  Future<void> _save({bool setStay = false, DayStay? stay, List<int>? docs, String? done}) async {
    try {
      final t = await busy(() => _repo.setDayInfo(widget.tripId, widget.day, setStay: setStay, stay: stay, docs: docs));
      if (mounted) setState(() => _trip = t);
      if (done != null) showMessage(done);
    } on TripException catch (e) {
      showMessage(e.offline ? 'You’re offline. Make the trip available offline to change it without internet.' : e.message, error: true);
    }
  }

  /* ---------------- where they stay ---------------- */

  /// The country of a city of the trip, for directions.
  String _countryOf(String city) {
    final places = asMaps(_trip?.plan.json['places']);
    for (final p in places) {
      if (asText(p['name']).toLowerCase() == city.toLowerCase()) return asText(p['country']);
    }
    return places.length == 1 ? asText(places.first['country']) : '';
  }

  Destination _stayDestination(DayStay s) {
    final city = asText(_day['city']);
    if (s.kind == 'home' || s.name.toLowerCase() == 'home') return Destination(s.address.isNotEmpty ? s.address : 'Home', kind: 'Your stay');
    return Destination(s.name, city: s.address.isNotEmpty ? s.address : city, country: _countryOf(city), kind: 'Your stay');
  }

  Future<void> _chooseStay() async {
    final plan = _trip!.plan;
    final city = asText(_day['city']).toLowerCase();
    final hotels = [...plan.hotels]..sort((a, b) => (asText(b['city']).toLowerCase() == city ? 1 : 0) - (asText(a['city']).toLowerCase() == city ? 1 : 0));
    final current = DayStay.of(_day);
    // stays already set on other days of this trip
    final others = <String, DayStay>{
      for (final d in plan.itinerary)
        if (DayStay.of(d) case final s? when s.name != current?.name) s.name.toLowerCase(): s,
    };
    final picked = await Get.bottomSheet<Object>(
      SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            children: [
              Text('Where do you stay on day ${widget.day}?', style: heading(19)),
              const SizedBox(height: 8),
              for (final s in others.values) _pickTile(Icons.history_rounded, s.name, s.address.isEmpty ? 'Also on another day' : s.address, s),
              for (final h in hotels.take(8))
                _pickTile(
                  Icons.hotel_rounded,
                  asText(h['name']),
                  ['Suggested hotel', asText(h['area']), asText(h['city'])].where((x) => x.isNotEmpty).join(' · '),
                  DayStay(asText(h['name']), address: [asText(h['area']), asText(h['city'])].where((x) => x.isNotEmpty).join(', '), kind: 'hotel'),
                ),
              _pickTile(Icons.home_rounded, 'Home', 'With family or friends, or your own place', 'home'),
              _pickTile(Icons.edit_location_alt_outlined, 'Another place', 'Type its name and address', 'other'),
              if (current != null) _pickTile(Icons.delete_outline_rounded, 'Remove', 'No stay for this day', 'remove'),
            ],
          ),
        ),
      ),
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    );
    if (picked == null) return;
    if (picked is DayStay) return _save(setStay: true, stay: picked, done: 'Saved: ${picked.name}.');
    if (picked == 'remove') return _save(setStay: true, done: 'Stay removed from this day.');
    final home = picked == 'home';
    final r = await _stayDialog(home ? 'Home' : 'Another place', name: home ? 'Home' : (current?.kind == 'other' ? current!.name : ''), address: current?.address ?? '', askName: !home);
    if (r == null) return;
    await _save(setStay: true, stay: DayStay(r.$1, address: r.$2, kind: home ? 'home' : 'other'), done: 'Saved: ${r.$1}.');
  }

  Widget _pickTile(IconData icon, String title, String sub, Object value) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: IconTile(icon, color: AppColors.accent, background: AppColors.mint, size: 40),
    title: Text(title, style: body(15, weight: FontWeight.w800)),
    subtitle: Text(sub, style: body(12.5, color: AppColors.muted)),
    onTap: () => Get.back(result: value),
  );

  Future<(String, String)?> _stayDialog(String title, {String name = '', String address = '', bool askName = true}) {
    final n = TextEditingController(text: name), a = TextEditingController(text: address);
    return Get.dialog<(String, String)>(
      AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (askName) TextField(controller: n, autofocus: true, maxLength: 120, decoration: const InputDecoration(labelText: 'Name (e.g. Airbnb in Shibuya)')),
            TextField(controller: a, autofocus: !askName, maxLength: 200, decoration: const InputDecoration(labelText: 'Address')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final nm = askName ? n.text.trim() : 'Home';
              if (nm.isEmpty || (!askName && a.text.trim().isEmpty)) return;
              Get.back(result: (nm, a.text.trim()));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  /* ---------------- the day's tickets and documents ---------------- */

  Future<void> _pickDocs(List<int> linked) async {
    await _bag.load(quiet: true);
    final b = _bag.bag.value;
    if (b == null) return;
    final free = b.items.where((i) => !linked.contains(i.id)).toList();
    if (free.isEmpty) {
      showMessage('Everything in the Travel Bag is already on this day. Add a new one instead.');
      return;
    }
    final groups = {for (final g in b.groups) g.id: g.name};
    final chosen = <int>{};
    final ok = await Get.bottomSheet<bool>(
      StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('From your Travel Bag', style: heading(19))),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final it in free)
                        CheckboxListTile(
                          value: chosen.contains(it.id),
                          onChanged: (v) => setSheet(() => v == true ? chosen.add(it.id) : chosen.remove(it.id)),
                          title: Text(it.name, style: body(15, weight: FontWeight.w800)),
                          subtitle: Text(groups[it.groupId] ?? '', style: body(12.5, color: AppColors.muted)),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Get.back(result: true), child: const Text('Add to this day'))),
                ),
              ],
            ),
          ),
        ),
      ),
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    );
    if (ok == true && chosen.isNotEmpty) {
      await _save(docs: [...linked, ...chosen], done: chosen.length == 1 ? 'Added to day ${widget.day}.' : '${chosen.length} added to day ${widget.day}.');
    }
  }

  /// A new document: into the Travel Bag (a traveller's group, or "Shared"), and onto this day.
  Future<void> _addNew(List<int> linked) async {
    await _bag.load(quiet: true);
    var groups = _bag.bag.value?.groups ?? const <BagGroup>[];
    if (groups.isEmpty) {
      final ok = await _bag.run((r) => r.saveGroup(widget.tripId, name: 'Shared'));
      if (!ok) return;
      groups = _bag.bag.value?.groups ?? const <BagGroup>[];
      if (groups.isEmpty) return;
    }
    BagGroup? group = groups.length == 1 ? groups.first : null;
    group ??= await Get.bottomSheet<BagGroup>(
      SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          children: [
            Text('Whose is it?', style: heading(19)),
            const SizedBox(height: 4),
            Text('It goes in that part of the Travel Bag, and on this day.', style: body(13, color: AppColors.muted)),
            for (final g in groups)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: CircleAvatar(backgroundColor: AppColors.peach, child: Text(g.name.isEmpty ? '?' : g.name.characters.first.toUpperCase(), style: heading(15, color: AppColors.accent))),
                title: Text(g.name, style: body(15, weight: FontWeight.w800)),
                onTap: () => Get.back(result: g),
              ),
          ],
        ),
      ),
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    );
    if (group == null) return;
    _bag.onAdded = (ids) {
      _bag.onAdded = null;
      unawaited(_save(docs: [...dayDocs(_day), ...ids]));
    };
    await showAddSheet(_bag, group);
  }

  @override
  Widget build(BuildContext context) {
    final t = _trip;
    if (t == null) {
      return Scaffold(
        appBar: AppBar(title: Text('Day ${widget.day}')),
        body: _error != null ? NestiyMessage(pose: NestiyPose.oops, title: 'This day couldn’t be opened', text: _error) : const Center(child: CircularProgressIndicator()),
      );
    }
    final d = _day;
    final stay = DayStay.of(d);
    final docs = dayDocs(d);
    final date = DateTime.tryParse(asText(d['date']));
    return Scaffold(
      appBar: AppBar(title: Text('Day ${widget.day}')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            Text(
              [if (date != null) DateFormat('EEEE d MMMM').format(date), asText(d['city'])].where((s) => s.isNotEmpty).join(' · ').toUpperCase(),
              style: body(12, color: AppColors.accent, weight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            Text(asText(d['title']), style: heading(22)),
            const SizedBox(height: 10),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (k, label, color) in [('morning', 'Morning', AppColors.glow), ('afternoon', 'Afternoon', AppColors.roof), ('evening', 'Evening', AppColors.wing)])
                    if (asText(d[k]).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 5, right: 10), decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(text: '$label · ', style: body(14, weight: FontWeight.w900)),
                                    TextSpan(text: asText(d[k]), style: body(14, color: AppColors.muted, weight: FontWeight.w700)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  if (asText(d['tip']).isNotEmpty) Text('Tip: ${asText(d['tip'])}', style: body(13.5, color: AppColors.accent)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Material(
              color: AppColors.peach,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Get.to(() => ShotsPage(tripId: widget.tripId, day: widget.day, plan: t.plan)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Row(
                    children: [
                      const Nestiy(NestiyPose.wink, size: 56),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.photo_camera_rounded, size: 18, color: AppColors.roof),
                                const SizedBox(width: 6),
                                Text('Nestiy’s shot', style: heading(16, color: AppColors.roof)),
                              ],
                            ),
                            Text(
                              dayShots(d).isEmpty ? 'Today’s popular photo spots, and how to take the shot' : dayShots(d).map((s) => s.name).join(' · '),
                              style: body(13, color: AppColors.ink),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: AppColors.roof),
                    ],
                  ),
                ),
              ),
            ),
            _heading(Icons.hotel_rounded, 'Tonight’s stay'),
            AppCard(
              child: stay == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Add where you stay tonight, a hotel or home, and get back to it in one tap from wherever you are.', style: body(14, color: AppColors.muted)),
                        const SizedBox(height: 10),
                        FilledButton.icon(onPressed: _chooseStay, icon: const Icon(Icons.add_rounded), label: const Text('Add where you stay')),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            IconTile(stay.kind == 'home' ? Icons.home_rounded : Icons.hotel_rounded, color: AppColors.wing, background: AppColors.lavender, size: 44),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(stay.name, style: heading(16)),
                                  if (stay.address.isNotEmpty) Text(stay.address, style: body(13, color: AppColors.muted)),
                                ],
                              ),
                            ),
                            TextButton(onPressed: _chooseStay, child: const Text('Change')),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => showGetThere(_stayDestination(stay), t.plan),
                            icon: const Icon(Icons.directions_rounded),
                            label: Text(stay.kind == 'home' ? 'Way home from here' : 'Way back to your stay'),
                          ),
                        ),
                      ],
                    ),
            ),
            _heading(Icons.confirmation_number_outlined, 'Tickets and documents'),
            Obx(() {
              final b = _bag.bag.value;
              final items = b == null ? const <BagItem>[] : [for (final id in docs) ?b.items.where((i) => i.id == id).firstOrNull];
              final groups = {for (final g in b?.groups ?? const <BagGroup>[]) g.id: g.name};
              return AppCard(
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (b == null && docs.isNotEmpty)
                      const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                    else if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(2, 6, 6, 4),
                        child: Text(
                          'Keep this day’s tickets, bookings and passes here, one tap away. Pick them from your Travel Bag, or add a new one.',
                          style: body(14, color: AppColors.muted),
                        ),
                      )
                    else
                      for (final it in items)
                        BagItemRow(
                          controller: _bag,
                          item: it,
                          groupName: groups[it.groupId],
                          trailing: IconButton(
                            tooltip: 'Take ${it.name} off this day',
                            icon: Icon(Icons.close_rounded, color: AppColors.muted),
                            onPressed: () => _save(docs: [for (final x in docs) if (x != it.id) x], done: 'Taken off this day. It’s still in the Travel Bag.'),
                          ),
                        ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(onPressed: () => _pickDocs(docs), icon: const Icon(Icons.luggage_outlined, size: 18), label: const Text('From Travel Bag')),
                        OutlinedButton.icon(onPressed: () => _addNew(docs), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add new')),
                      ],
                    ),
                  ],
                ),
              );
            }),
            _heading(Icons.directions_rounded, 'Getting around'),
            AppCard(
              onTap: () => Get.to(() => GetTherePage(plan: t.plan, title: t.title)),
              child: Row(
                children: [
                  IconTile(Icons.directions_rounded, color: AppColors.skyText, background: AppColors.skyTint, size: 44),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Get there: walk, public transport or taxi to any place, then Google Maps', style: body(14, weight: FontWeight.w800))),
                  Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heading(IconData icon, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
    child: Row(
      children: [
        Icon(icon, size: 20, color: AppColors.accent),
        const SizedBox(width: 8),
        Text(text, style: heading(17)),
      ],
    ),
  );
}
