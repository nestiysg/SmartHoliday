import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../trips/models.dart';
import '../../widgets/common.dart';
import 'bag_actions.dart';

/// Shared state of one trip's Travel Bag, used by the bag and group screens.
class BagController extends GetxController {
  BagController(this.tripId);
  final int tripId;
  final _repo = Get.find<TripRepository>();

  final bag = Rxn<Bag>();
  final error = RxnString();
  final offlineError = false.obs;
  final travellers = <String>[].obs;
  late final Worker _watch;

  @override
  void onInit() {
    super.onInit();
    load();
    _watch = ever(_repo.revision, (_) => load(quiet: true));
  }

  @override
  void onClose() {
    _watch.dispose();
    super.onClose();
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet) error.value = null;
    try {
      bag.value = await _repo.bag(tripId);
      final t = await _repo.trip(tripId).then((t) => t.plan.trip).catchError((_) => <String, dynamic>{});
      final adults = asNum(t['adults'])?.toInt() ?? 0, kids = asNum(t['children'])?.toInt() ?? 0;
      travellers.assignAll(['Shared', for (var i = 1; i <= adults; i++) 'Adult $i', for (var i = 1; i <= kids; i++) 'Child $i']);
    } on TripException catch (e) {
      if (!quiet) {
        error.value = e.message;
        offlineError.value = e.offline;
      }
    }
  }

  /// Called with the ids of documents a change added (e.g. to link them to a day of the trip).
  void Function(List<int> ids)? onAdded;

  /// Runs a change and shows the Travel Bag it leaves.
  Future<bool> run(Future<Bag> Function(TripRepository repo) change, {String? done}) async {
    try {
      final before = {for (final i in bag.value?.items ?? const <BagItem>[]) i.id};
      bag.value = await change(_repo);
      final added = [for (final i in bag.value!.items) if (!before.contains(i.id)) i.id];
      if (added.isNotEmpty) onAdded?.call(added);
      if (done != null) showMessage(done);
      return true;
    } on TripException catch (e) {
      showMessage(e.offline ? 'You’re offline. Make the trip available offline to change its Travel Bag without internet.' : e.message, error: true);
      return false;
    }
  }
}

/// The Travel Bag: a group per traveller (or "Shared"), each holding PDFs, photos, links and notes.
class BagPage extends StatefulWidget {
  const BagPage({super.key, required this.tripId, required this.title});
  final int tripId;
  final String title;

  @override
  State<BagPage> createState() => _BagPageState();
}

class _BagPageState extends State<BagPage> {
  late final BagController _c = Get.put(BagController(widget.tripId), tag: 'bag-${widget.tripId}');
  final _repo = Get.find<TripRepository>();
  String _q = '';

  @override
  void dispose() {
    Get.delete<BagController>(tag: 'bag-${widget.tripId}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Obx(() {
        final b = _c.bag.value;
        if (b == null) {
          return SafeArea(
            child: Column(
              children: [
                Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.all(12), child: RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: Get.back))),
                Expanded(
                  child: _c.error.value == null
                      ? const NestiyMessage(pose: NestiyPose.travel, title: 'Opening your Travel Bag…')
                      : NestiyMessage(pose: NestiyPose.sleeping, title: _c.offlineError.value ? 'This Travel Bag needs internet' : 'Something went wrong', text: _c.error.value, action: 'Try again', onAction: _c.load),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            if (_repo.isOffline(widget.tripId)) await _repo.refreshOfflineTrip(widget.tripId);
            await _c.load(quiet: true);
          },
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              SafeArea(bottom: false, child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: _hero())),
              Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: _search()),
              Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: _storage(b)),
              const SizedBox(height: 14),
              if (_q.isNotEmpty) ..._results(b) else ..._groups(b),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.muted),
                    const SizedBox(width: 6),
                    Flexible(child: Text('Only you can see your Travel Bag · synced with nestiy.com', style: body(12, color: AppColors.muted), textAlign: TextAlign.center)),
                  ],
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        );
      }),
    );
  }

  Widget _hero() => SkyPanel(
    padding: const EdgeInsets.fromLTRB(14, 12, 0, 0),
    child: SizedBox(
      height: 184,
      child: Stack(
        children: [
          Positioned(right: -6, bottom: -10, child: const Nestiy(NestiyPose.travel, size: 172)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: Get.back),
              const SizedBox(height: 12),
              SizedBox(
                width: 180,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Travel Bag', style: heading(28)),
                    Text(widget.title, style: body(14, color: AppColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 6),
                    Text('Tickets, passports, bookings and notes, all in one place.', style: body(13)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _search() => TextField(
    onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
    decoration: InputDecoration(
      hintText: 'Search name, booking ref, passport…',
      prefixIcon: const Icon(Icons.search_rounded),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
    ),
  );

  // Only the space used: the account's limit is mentioned only when it is reached (limit_notice.dart).
  Widget _storage(Bag b) {
    return Row(
      children: [
        Expanded(child: Text('${formatBytes(b.usedBytes)} used', style: body(13, color: AppColors.muted, weight: FontWeight.w800))),
        Obx(() => _repo.isOffline(widget.tripId) ? Tag('On this phone', color: AppColors.mintText, background: AppColors.mint, icon: Icons.offline_pin_rounded) : const SizedBox.shrink()),
      ],
    );
  }

  List<Widget> _groups(Bag b) {
    final groups = b.groups;
    final quick = _c.travellers.where((n) => !groups.any((g) => g.name.toLowerCase() == n.toLowerCase())).take(4).toList();
    return [
      if (groups.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            children: [
              Text('Pack your Travel Bag', style: heading(19)),
              const SizedBox(height: 6),
              Text(
                'Make a group for each traveller (or one shared group), then add tickets, visas, passports, hotel bookings, links and notes.',
                textAlign: TextAlign.center,
                style: body(14, color: AppColors.muted),
              ),
            ],
          ),
        ),
      // the groups' rows together in one glass card (Glass theme lists)
      if (groups.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: AppCard(
            radius: 20,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, g) in groups.indexed) ...[if (i > 0) const Divider(height: 1, indent: 14, endIndent: 14), _groupCard(b, g)],
              ],
            ),
          ),
        ),
      if (quick.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Quick add', style: body(13, color: AppColors.muted)),
              for (final n in quick)
                ActionChip(
                  label: Text('+ $n'),
                  onPressed: () => _c.run((r) => r.saveGroup(widget.tripId, name: n)),
                  shape: const StadiumBorder(),
                  side: BorderSide(color: AppColors.line),
                  backgroundColor: AppColors.card,
                ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(backgroundColor: Colors.transparent, side: BorderSide(color: AppColors.line, width: 2)),
          onPressed: () async {
            final name = await textInputDialog('New group', label: 'Group name, e.g. a traveller’s name', action: 'Create group', maxLength: 60);
            if (name != null && name.isNotEmpty) await _c.run((r) => r.saveGroup(widget.tripId, name: name));
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('New group'),
        ),
      ),
    ];
  }

  Widget _groupCard(Bag b, BagGroup g) {
    final items = b.itemsIn(g.id);
    int n(BagKind k, {bool? image}) => items.where((i) => i.kind == k && (image == null || i.isImage == image)).length;
    final pdf = n(BagKind.file, image: false), photos = n(BagKind.file, image: true), links = n(BagKind.link), notes = n(BagKind.text);
    final colors = [(AppColors.peach, AppColors.accent), (AppColors.skyTint, AppColors.skyText), (AppColors.mint, AppColors.mintText), (AppColors.lavender, AppColors.lavenderText)];
    final (bg, fg) = colors[g.id.abs() % colors.length];
    return InkWell(
      onTap: () => Get.to(() => BagGroupPage(tripId: widget.tripId, groupId: g.id)),
      child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          CircleAvatar(
            radius: 23,
            backgroundColor: bg,
            child: g.name.toLowerCase() == 'shared' ? Icon(Icons.luggage_outlined, color: fg) : Text(String.fromCharCode(g.name.runes.first).toUpperCase(), style: heading(18, color: fg)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: g.name, style: heading(16)),
                      TextSpan(text: ' · ${items.length} document${items.length == 1 ? '' : 's'}', style: body(13, color: AppColors.muted)),
                    ],
                  ),
                ),
                if (items.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (pdf > 0) Tag('$pdf PDF', color: AppColors.accent, background: AppColors.peach),
                      if (photos > 0) Tag('$photos photo${photos == 1 ? '' : 's'}', color: AppColors.skyText, background: AppColors.skyTint),
                      if (links > 0) Tag('$links link${links == 1 ? '' : 's'}', color: AppColors.lavenderText, background: AppColors.lavender),
                      if (notes > 0) Tag('$notes note${notes == 1 ? '' : 's'}', color: AppColors.mintText, background: AppColors.mint),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
      ),
    );
  }

  List<Widget> _results(Bag b) {
    final found = b.items.where((i) => i.searchText.contains(_q)).toList();
    final names = {for (final g in b.groups) g.id: g.name};
    return [
      if (found.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text('Nothing found for “$_q”.', textAlign: TextAlign.center, style: body(14, color: AppColors.muted))),
      if (found.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: AppCard(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                for (final (i, it) in found.indexed) ...[if (i > 0) const Divider(height: 1), BagItemRow(controller: _c, item: it, groupName: names[it.groupId])],
              ],
            ),
          ),
        ),
    ];
  }
}

/// One group: its documents, its own search, and "Add".
class BagGroupPage extends StatefulWidget {
  const BagGroupPage({super.key, required this.tripId, required this.groupId});
  final int tripId;
  final int groupId;

  @override
  State<BagGroupPage> createState() => _BagGroupPageState();
}

class _BagGroupPageState extends State<BagGroupPage> {
  late final BagController _c = Get.find<BagController>(tag: 'bag-${widget.tripId}');
  String _q = '';
  late int _groupId = widget.groupId;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final b = _c.bag.value;
      // A group made offline gets the website's id once it is sent: follow it.
      final sent = Get.find<TripRepository>().sentIds[_groupId];
      if (sent != null) _groupId = sent;
      final g = b?.groups.where((g) => g.id == _groupId).firstOrNull;
      if (b == null || g == null) return Scaffold(appBar: AppBar(), body: const NestiyMessage(pose: NestiyPose.sleeping, title: 'This group is no longer here'));
      final group = g;
      final items = b.itemsIn(group.id);
      final shown = _q.isEmpty ? items : items.where((i) => i.searchText.contains(_q)).toList();
      final photos = shown.where((i) => i.kind == BagKind.file && i.isImage).toList();
      final rest = shown.where((i) => !(i.kind == BagKind.file && i.isImage)).toList();
      return Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(
            children: [
              CircleAvatar(radius: 20, backgroundColor: AppColors.peach, child: Text(String.fromCharCode(group.name.runes.first).toUpperCase(), style: heading(16, color: AppColors.accent))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(group.name, style: heading(20), overflow: TextOverflow.ellipsis),
                    Text('${items.length} document${items.length == 1 ? '' : 's'} · Travel Bag', style: body(12.5, color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Group options',
              onSelected: (v) async {
                if (v == 'rename') {
                  final name = await textInputDialog('Rename group', initial: group.name, maxLength: 60);
                  if (name != null && name.isNotEmpty) await _c.run((r) => r.saveGroup(widget.tripId, id: group.id, name: name));
                } else if (await confirmDialog('Delete “${group.name}”?', 'The group and its ${items.length} document${items.length == 1 ? '' : 's'} will be deleted, on the website too.')) {
                  if (await _c.run((r) => r.deleteGroup(widget.tripId, group.id), done: 'Group deleted.')) Get.back();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'rename', child: Text('Rename group')),
                PopupMenuItem(value: 'delete', child: Text('Delete group', style: TextStyle(color: AppColors.danger))),
              ],
            ),
          ],
        ),
        // the glossy green button with its own glow (Glass theme)
        floatingActionButton: SizedBox(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 56), shape: const StadiumBorder()),
            onPressed: () => showAddSheet(_c, group),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add'),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          children: [
            if (items.length > 3)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: TextField(
                  onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                  decoration: InputDecoration(hintText: 'Search in ${group.name}', prefixIcon: const Icon(Icons.search_rounded)),
                ),
              ),
            if (items.isEmpty)
              const SizedBox(height: 360, child: NestiyMessage(pose: NestiyPose.travel, title: 'Nothing packed yet', text: 'Tap Add to put tickets, passports, bookings, links or notes in here.')),
            if (items.isNotEmpty && shown.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text('No matches in this group.', textAlign: TextAlign.center, style: body(14, color: AppColors.muted))),
            if (photos.isNotEmpty)
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.92,
                children: [for (final p in photos) PhotoTile(controller: _c, item: p)],
              ),
            if (rest.isNotEmpty) ...[
              const SizedBox(height: 12),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: Column(
                  children: [
                    for (final (i, it) in rest.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      BagItemRow(controller: _c, item: it),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}
