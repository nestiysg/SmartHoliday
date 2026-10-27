import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../services/holiday_api.dart';
import '../../services/plan_watcher.dart';
import '../../widgets/common.dart';
import '../../widgets/offline_toggle.dart';
import '../account/profile_tab.dart';
import '../globe/globe_tab.dart';
import '../plan/plan_form_page.dart';
import '../plan/planning_page.dart';
import '../trips/trip_page.dart';
import '../trips/trips_tab.dart';
import 'explore_tab.dart';

/// The app's tabs: Explore · Trips · Plan · Globe · Profile.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.userId});
  final int userId;

  @override
  State<HomeShell> createState() => HomeShellState();

  static HomeShellState? of(BuildContext context) => context.findAncestorStateOfType<HomeShellState>();
}

class HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  final _repo = Get.find<TripRepository>();
  final PlanWatcher? _watcher = Get.isRegistered<PlanWatcher>() ? Get.find<PlanWatcher>() : null;
  Worker? _ready;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
    final w = _watcher;
    if (w != null) {
      _ready = ever(w.ready, _planReady);
      if (w.ready.value != null) WidgetsBinding.instance.addPostFrameCallback((_) => _planReady(w.ready.value));
    }
  }

  /// A trip plan finished while its planning screen wasn't open: open it if the person just came
  /// back to the app (e.g. from the notification), otherwise say so.
  Future<void> _planReady(PlanProgress? p) async {
    final w = _watcher!;
    if (p == null || p.tripId == null || w.pageOpen) return;
    w.ready.value = null;
    await _repo.loadTrips().catchError((_) {});
    final title = _repo.trips.where((t) => t.id == p.tripId).firstOrNull?.title ?? (p.title.isNotEmpty ? p.title : 'Your trip');
    void open() => Get.to(() => TripPage(tripId: p.tripId!, title: title));
    final justBack = w.resumedAt != null && DateTime.now().difference(w.resumedAt!) < const Duration(seconds: 6);
    if (justBack) {
      open();
    } else {
      showMessage('Your trip “$title” is ready.', action: 'View', onAction: open);
    }
  }

  Future<void> _start() async {
    await _repo.ensureOwner(widget.userId);
    await _repo.loadTrips().catchError((_) {});
    await _repo.flush().catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ready?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _repo.connectionChanged(true);
  }

  void showTab(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final problems = _repo.problems;
    return Scaffold(
      // One safe area for the whole screen: the tabs' own SafeArea then adds nothing on top
      // (before, the top inset was added twice, leaving a big gap above every tab).
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const OfflineBanner(),
            if (_watcher != null) _PlanningBanner(_watcher),
            Obx(() {
              if (problems.isEmpty) return const SizedBox.shrink();
              return MaterialBanner(
                backgroundColor: AppColors.errorFill,
                content: Text(problems.first, style: body(13, color: AppColors.danger)),
                leading: Icon(Icons.error_outline, color: AppColors.danger),
                actions: [TextButton(onPressed: () => problems.removeAt(0), child: const Text('OK'))],
              );
            }),
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  // Only the tab on screen runs animations (the globe turns only while it is seen).
                  for (final (i, tab) in const [ExploreTab(), TripsTab(), SizedBox.shrink(), GlobeTab(), ProfileTab()].indexed) TickerMode(enabled: i == _tab, child: tab),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _NavBar(
        index: _tab,
        onTap: (i) {
          if (i == 2) {
            // a plan is being made: show it (the website makes one plan at a time)
            final w = _watcher;
            final p = w?.progress.value;
            Get.to(() => w != null && w.active && p != null && !p.done ? const PlanningPage() : const PlanFormPage());
          } else {
            showTab(i);
          }
        },
      ),
    );
  }
}

/// "Nestiy is planning your trip…" on every tab while a plan is being made.
class _PlanningBanner extends StatelessWidget {
  const _PlanningBanner(this.watcher);
  final PlanWatcher watcher;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final p = watcher.progress.value;
      final snag = watcher.error.value != null;
      if (p == null || p.done || !watcher.active) return const SizedBox.shrink();
      return Material(
        color: snag ? AppColors.errorFill : AppColors.skyTint,
        child: InkWell(
          onTap: () => Get.to(() => const PlanningPage()),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                if (snag)
                  Icon(Icons.error_outline, color: AppColors.danger, size: 22)
                else
                  SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.skyText)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    snag ? 'Your trip plan hit a snag' : 'Nestiy is planning your trip… ${p.finishedCount} of ${p.steps} done',
                    style: body(13.5, color: snag ? AppColors.danger : AppColors.ink, weight: FontWeight.w800),
                  ),
                ),
                Text('View', style: body(13.5, color: AppColors.accent, weight: FontWeight.w900)),
                Icon(Icons.chevron_right_rounded, color: AppColors.accent),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.explore_outlined, 'Explore'),
      (Icons.luggage_outlined, 'Trips'),
      (Icons.add_rounded, 'Plan'),
      (Icons.public_rounded, 'Globe'),
      (Icons.person_outline_rounded, 'Profile'),
    ];
    return Container(
      decoration: BoxDecoration(color: AppColors.card, border: Border(top: BorderSide(color: AppColors.line))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: items[i].$2,
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => onTap(i),
                      child: i == 2
                          ? Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.bottomCenter,
                              children: [
                                Positioned(
                                  top: -14,
                                  child: Container(
                                    width: 54,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                      boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))],
                                    ),
                                    child: Icon(Icons.add_rounded, color: AppColors.onPrimary, size: 30),
                                  ),
                                ),
                                Positioned(bottom: 6, child: Text('Plan', style: body(12, weight: FontWeight.w800))),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(items[i].$1, size: 26, color: i == index ? AppColors.accent : AppColors.muted),
                                const SizedBox(height: 2),
                                Text(items[i].$2, style: body(12, color: i == index ? AppColors.accent : AppColors.muted, weight: i == index ? FontWeight.w900 : FontWeight.w700)),
                              ],
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown while a tab's first load is running.
class LoadingNestiy extends StatelessWidget {
  const LoadingNestiy({super.key, this.label = 'Nestiy is fetching your trips…'});
  final String label;

  @override
  Widget build(BuildContext context) => NestiyMessage(pose: NestiyPose.thinking, title: label);
}
