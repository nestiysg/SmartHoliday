import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../api/api_client.dart';
import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../services/holiday_api.dart';
import '../../services/plan_watcher.dart';
import '../../widgets/common.dart';
import '../../widgets/limit_notice.dart';
import '../trips/trip_page.dart';

/// "Nestiy is planning your trip…". The website makes the plan by itself, so the person can
/// leave this screen or the app; [PlanWatcher] follows it and tells them when it's ready.
class PlanningPage extends StatefulWidget {
  const PlanningPage({super.key, this.inputs, this.title = ''});

  /// The form's fields for a new plan (null: show the plan already being made).
  final Map<String, dynamic>? inputs;
  final String title;

  @override
  State<PlanningPage> createState() => _PlanningPageState();
}

class _PlanningPageState extends State<PlanningPage> {
  final _watcher = Get.find<PlanWatcher>();
  String? _startError;

  /// The account reached its trip plans for this month (only says which limit; see limit_notice.dart).
  AccountLimit? _limit;
  StreamSubscription<PlanProgress?>? _ready;

  static const _stepNames = ['Day-by-day plan & local events', 'Flights & hotels for your dates', 'Visa, food, transport & budget'];

  @override
  void initState() {
    super.initState();
    _watcher.pageOpen = true;
    _ready = _watcher.ready.listen((p) {
      if (p != null && mounted) _open(p);
    });
    if (widget.inputs != null) _start();
  }

  @override
  void dispose() {
    _watcher.pageOpen = false;
    _ready?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _startError = null;
      _limit = null;
    });
    try {
      await _watcher.start(widget.inputs!);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _startError = e.message;
          _limit = e.limit;
        });
      }
    }
  }

  Future<void> _open(PlanProgress p) async {
    _watcher.ready.value = null;
    final repo = Get.find<TripRepository>();
    await repo.loadTrips().catchError((_) {});
    final title = repo.trips.where((t) => t.id == p.tripId).firstOrNull?.title ?? (p.title.isNotEmpty ? p.title : 'Your trip');
    Get.off(() => TripPage(tripId: p.tripId!, title: title));
    showMessage('Your plan is ready and saved in My trips, here and on nestiy.com.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.sky,
      appBar: AppBar(backgroundColor: AppColors.sky),
      body: Obx(() {
        final p = _watcher.progress.value ?? const PlanProgress(step: 1, steps: 3);
        if (_limit != null) {
          final (title, message) = limitNoticeText(_limit!);
          return NestiyMessage(pose: NestiyPose.thinking, title: title, text: '$message\n\n$limitNoticeAccountLine', action: 'OK', onAction: () => Get.back());
        }
        final error = _startError ?? _watcher.error.value;
        if (error != null) {
          return NestiyMessage(
            pose: NestiyPose.oops,
            title: 'Nestiy hit a snag',
            text: error,
            action: 'Try again',
            onAction: _startError != null ? _start : (_watcher.active ? _watcher.retry : () => Get.back()),
          );
        }
        final steps = p.steps;
        final pct = (p.finishedCount / steps).clamp(0.0, 1.0);
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
          children: [
            const Center(child: Nestiy(NestiyPose.thinking, size: 210)),
            Text('Nestiy is planning your trip…', textAlign: TextAlign.center, style: heading(25)),
            const SizedBox(height: 6),
            Text(p.stage.isNotEmpty ? p.stage : 'Usually a minute or two', textAlign: TextAlign.center, style: body(15, color: AppColors.muted)),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(value: pct == 0 ? null : pct, minHeight: 12, backgroundColor: AppColors.card),
            ),
            const SizedBox(height: 6),
            Text('${p.finishedCount} of $steps steps done', textAlign: TextAlign.center, style: body(13, color: AppColors.muted, weight: FontWeight.w800)),
            const SizedBox(height: 18),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < steps; i++) ...[
                    if (i > 0) const Divider(),
                    SizedBox(
                      height: 52,
                      child: Row(
                        children: [
                          if (p.done || p.finished.contains(i + 1))
                            CircleAvatar(radius: 15, backgroundColor: AppColors.mint, child: Icon(Icons.check_rounded, size: 18, color: AppColors.mintText))
                          else if (p.working(i + 1))
                            SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, backgroundColor: AppColors.peach))
                          else
                            CircleAvatar(radius: 15, backgroundColor: AppColors.soft, child: Text('${i + 1}', style: body(13, color: AppColors.muted, weight: FontWeight.w900))),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              i < _stepNames.length ? _stepNames[i] : 'Step ${i + 1}',
                              style: body(15, color: p.working(i + 1) || p.finished.contains(i + 1) ? AppColors.ink : AppColors.muted, weight: p.working(i + 1) ? FontWeight.w900 : FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_watcher.runsOnWebsite.value) ...[
              AppCard(
                shadow: false,
                color: AppColors.skyTint,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.notifications_active_outlined, color: AppColors.skyText),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('This can take a little while', style: body(14.5, weight: FontWeight.w900)),
                          const SizedBox(height: 3),
                          Text(
                            'You don’t need to wait here. Use other apps or other parts of My Holiday, and Nestiy will notify you when your trip is ready. It’s saved in My trips, here and on nestiy.com.',
                            style: body(13.5, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => Get.back(),
                icon: const Icon(Icons.notifications_none_rounded, size: 20),
                label: const Text('OK, notify me when it’s ready'),
              ),
            ] else
              AppCard(
                shadow: false,
                color: AppColors.notice,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.phone_iphone_rounded, color: AppColors.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Keep My Holiday open', style: body(14.5, weight: FontWeight.w900)),
                          const SizedBox(height: 3),
                          Text(
                            'Nestiy plans while this app is open. If you switch to another app, planning pauses; come back within a few minutes and it carries on. The trip is saved in My trips, here and on nestiy.com.',
                            style: body(13.5, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      }),
    );
  }
}
