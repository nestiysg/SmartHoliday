import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../checklist/checklist_builder.dart';
import '../../offline/trip_repository.dart';
import '../../widgets/common.dart';

/// The travel checklist: the same items as on the website, ticks saved to the account.
class ChecklistPage extends StatefulWidget {
  const ChecklistPage({super.key, required this.tripId, required this.title});
  final int tripId;
  final String title;

  @override
  State<ChecklistPage> createState() => _ChecklistPageState();
}

class _ChecklistPageState extends State<ChecklistPage> {
  final _repo = Get.find<TripRepository>();
  Checklist? _list;
  ChecklistState _st = ChecklistState();
  String? _error;
  bool _hideTicked = false;
  bool _onlyBuy = false;
  Timer? _save;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (_save?.isActive == true) {
      _save!.cancel();
      _persist();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final t = await _repo.trip(widget.tripId);
      setState(() {
        _list = buildChecklist(t.plan.json);
        _st = ChecklistState.fromJson(t.checklist);
      });
    } on TripException catch (e) {
      setState(() => _error = e.message);
    }
  }

  void _changed() {
    setState(() {});
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 700), _persist);
  }

  Future<void> _persist() async {
    try {
      await _repo.saveChecklist(widget.tripId, _st.copy());
    } on TripException catch (e) {
      showMessage(e.offline ? 'You’re offline: this tick wasn’t saved. Make the trip available offline to pack without internet.' : e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _list;
    return Scaffold(
      appBar: AppBar(title: const Text('Travel checklist'), actions: [if (c != null) _menu()]),
      body: c == null
          ? (_error == null
                ? const NestiyMessage(pose: NestiyPose.thinking, title: 'Nestiy is packing your list…')
                : NestiyMessage(pose: NestiyPose.sleeping, title: 'The checklist needs internet', text: _error, action: 'Try again', onAction: _load))
          : _body(c),
    );
  }

  Widget _menu() => PopupMenuButton<String>(
    tooltip: 'Options',
    onSelected: (v) async {
      if (v == 'hide') setState(() => _hideTicked = !_hideTicked);
      if (v == 'buy') setState(() => _onlyBuy = !_onlyBuy);
      if (v == 'reset' && await confirmDialog('Untick every item?', 'Your own items stay on the list.', confirm: 'Untick all')) {
        _st.done.clear();
        _changed();
      }
      if (v == 'restore') _restore();
    },
    itemBuilder: (_) {
      final removed = removedCount(_list!, _st);
      return [
        CheckedPopupMenuItem(value: 'hide', checked: _hideTicked, child: const Text('Hide ticked items')),
        CheckedPopupMenuItem(value: 'buy', checked: _onlyBuy, child: const Text('Only things to buy')),
        const PopupMenuItem(value: 'reset', child: Text('Untick all')),
        if (removed > 0) PopupMenuItem(value: 'restore', child: Text(_restoreLabel(removed))),
      ];
    },
  );

  static String _restoreLabel(int n) => 'Bring back $n removed item${n == 1 ? '' : 's'}';

  void _restore() {
    _st.removed.clear();
    _changed();
  }

  /// Takes an item off the list: the traveller's own items go, built-in items are remembered as
  /// removed (on the website too) and can be brought back.
  void _remove(ChecklistItem it) {
    final own = it.customId != null;
    final custom = own ? _st.custom.firstWhereOrNull((x) => x.id == it.customId) : null;
    final ticked = _st.done[it.key] == true;
    if (own) {
      _st.custom.removeWhere((x) => x.id == it.customId);
    } else if (!_st.removed.contains(it.key)) {
      _st.removed.add(it.key);
    }
    _st.done.remove(it.key);
    _changed();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Removed “${it.text}”'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              if (custom != null) {
                _st.custom.add(custom);
              } else {
                _st.removed.remove(it.key);
              }
              if (ticked) _st.done[it.key] = true;
              _changed();
            },
          ),
        ),
      );
  }

  Widget _body(Checklist c) {
    final groups = groupsWithCustom(c, _st);
    final total = groups.fold<int>(0, (n, g) => n + g.items.length);
    final done = groups.fold<int>(0, (n, g) => n + g.items.where((i) => _st.done[i.key] == true).length);
    final pct = total == 0 ? 0.0 : done / total;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        AppCard(
          child: Row(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(child: CircularProgressIndicator(value: pct, strokeWidth: 9, color: AppColors.mintText, backgroundColor: AppColors.soft, strokeCap: StrokeCap.round)),
                    Text('${(pct * 100).round()}%', style: heading(16)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$done of $total ready', style: heading(17)),
                    const SizedBox(height: 2),
                    Text('${c.who} · ${c.days} days · ${c.cls}', style: body(13, color: AppColors.muted)),
                    Obx(
                      () => Text(
                        _repo.isOffline(widget.tripId) ? 'On this phone: ticks sync to nestiy.com' : 'Ticks are saved to your account',
                        style: body(12, color: AppColors.mintText, weight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              const Nestiy(NestiyPose.wink, size: 70),
            ],
          ),
        ),
        if (c.facts.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final f in c.facts) Tag(f, color: AppColors.skyText, background: AppColors.skyTint)],
          ),
        ],
        const SizedBox(height: 4),
        for (final g in groups) _group(c, g),
        if (removedCount(c, _st) case final n when n > 0) ...[
          const SizedBox(height: 8),
          Center(child: TextButton.icon(onPressed: _restore, icon: const Icon(Icons.restore_rounded, size: 18), label: Text(_restoreLabel(n)))),
        ],
        const SizedBox(height: 14),
        Text(
          'Shopping links open each store’s own search. Nestiy doesn’t sell, check or guarantee these products and earns nothing from them. '
          '${c.weather?.src == 'typical' ? 'Weather is a typical guess for the season; check the forecast a few days before you go.' : 'Check the forecast a few days before you go.'}',
          style: body(12, color: AppColors.muted, weight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _group(Checklist c, ChecklistGroup g) {
    final items = g.items.where((i) => !(_hideTicked && _st.done[i.key] == true) && !(_onlyBuy && i.shop.isEmpty)).toList();
    final done = g.items.where((i) => _st.done[i.key] == true).length;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_icon(g.name), size: 20, color: AppColors.accent),
                const SizedBox(width: 8),
                Expanded(child: Text(g.name.toUpperCase(), style: body(13, color: AppColors.muted, weight: FontWeight.w900))),
                Text('$done/${g.items.length}', style: body(13, color: AppColors.muted)),
                const SizedBox(width: 8),
              ],
            ),
            for (final it in items) _row(c, it),
            TextButton.icon(onPressed: () => _addOwn(g.name), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add your own item')),
          ],
        ),
      ),
    );
  }

  Widget _row(Checklist c, ChecklistItem it) {
    final on = _st.done[it.key] == true;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        if (on) {
          _st.done.remove(it.key);
        } else {
          _st.done[it.key] = true;
        }
        _changed();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Checkbox(value: on, onChanged: (_) {
              if (on) {
                _st.done.remove(it.key);
              } else {
                _st.done[it.key] = true;
              }
              _changed();
            }),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(it.text, style: body(15, color: on ? AppColors.muted : AppColors.ink, weight: FontWeight.w800).copyWith(decoration: on ? TextDecoration.lineThrough : null)),
                    if (it.why.isNotEmpty) Text(it.why, style: body(12, color: AppColors.muted, weight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
            if (it.shop.isNotEmpty && !on)
              TextButton.icon(
                style: TextButton.styleFrom(backgroundColor: AppColors.peach, foregroundColor: AppColors.accent, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(horizontal: 12)),
                onPressed: () => _buy(c, it),
                icon: const Icon(Icons.shopping_cart_outlined, size: 16),
                label: const Text('Buy'),
              ),
            IconButton(
              tooltip: 'Remove from the list',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close_rounded, size: 20, color: AppColors.muted),
              onPressed: () => _remove(it),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addOwn(String cat) async {
    final v = await textInputDialog('Add to $cat', label: 'Item', action: 'Add');
    if (v == null || v.isEmpty) return;
    _st.custom.add(CustomItem(cat: cat, item: v, id: DateTime.now().millisecondsSinceEpoch.toRadixString(36)));
    _changed();
  }

  void _buy(Checklist c, ChecklistItem it) {
    Get.bottomSheet(
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Find “${it.shop}” at', style: heading(18)),
              const SizedBox(height: 10),
              for (final s in c.stores)
                ListTile(
                  title: Text(s.name, style: body(16)),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: () {
                    Get.back();
                    launchUrl(Uri.parse(s.url(it.shop)), mode: LaunchMode.externalApplication);
                  },
                ),
              Text('Tick it when it arrives.', style: body(12, color: AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _icon(String cat) => switch (cat) {
    'Documents' => Icons.badge_outlined,
    'Money' => Icons.payments_outlined,
    'Electronics' => Icons.power_outlined,
    'Clothing' => Icons.checkroom_outlined,
    'Toiletries' => Icons.soap_outlined,
    'Health' => Icons.medical_services_outlined,
    'Flight & comfort' => Icons.flight_outlined,
    'Activities' => Icons.hiking_outlined,
    'Local customs' => Icons.temple_buddhist_outlined,
    'Infant' || 'Toddler' => Icons.child_friendly_outlined,
    'Children' => Icons.backpack_outlined,
    'Teens' => Icons.headphones_outlined,
    'Before you leave' => Icons.home_outlined,
    _ => Icons.edit_note_rounded,
  };
}
