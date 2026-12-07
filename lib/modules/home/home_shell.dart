import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../services/holiday_api.dart';
import '../../services/plan_watcher.dart';
import '../../widgets/common.dart';
import '../../widgets/glass.dart';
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
      // the content scrolls behind the floating glass tab bar
      extendBody: true,
      // One safe area for the whole screen: the tabs' own SafeArea then adds nothing on top
      // (before, the top inset was added twice, leaving a big gap above every tab).
      body: GlassBackground(
        child: SafeArea(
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
      ),
      bottomNavigationBar: GlassTabBar(
        tabs: const [
          GlassTab(Icons.explore_outlined, 'Explore'),
          GlassTab(Icons.luggage_outlined, 'Trips'),
          GlassTab(Icons.add_rounded, 'Plan', action: true),
          GlassTab(Icons.public_rounded, 'Globe'),
          GlassTab(Icons.person_outline_rounded, 'Profile'),
        ],
        selected: _tab,
        onSelect: (i) {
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

/// Shown while a tab's first load is running.
class LoadingNestiy extends StatelessWidget {
  const LoadingNestiy({super.key, this.label = 'Nestiy is fetching your trips…'});
  final String label;

  @override
  Widget build(BuildContext context) => NestiyMessage(pose: NestiyPose.thinking, title: label);
}
