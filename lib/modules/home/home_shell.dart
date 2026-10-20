import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/offline_toggle.dart';
import '../account/profile_tab.dart';
import '../globe/globe_tab.dart';
import '../plan/plan_form_page.dart';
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
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    await _repo.ensureOwner(widget.userId);
    await _repo.loadTrips().catchError((_) {});
    await _repo.flush().catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
            Get.to(() => const PlanFormPage());
          } else {
            showTab(i);
          }
        },
      ),
    );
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
