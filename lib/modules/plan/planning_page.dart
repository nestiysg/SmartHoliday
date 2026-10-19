import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../api/api_client.dart';
import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../services/holiday_api.dart';
import '../../widgets/common.dart';
import '../trips/trip_page.dart';

/// "Nestiy is planning your trip…": runs the website's planner step by step.
class PlanningPage extends StatefulWidget {
  const PlanningPage({super.key, required this.inputs, this.title = ''});
  final Map<String, dynamic> inputs;
  final String title;

  @override
  State<PlanningPage> createState() => _PlanningPageState();
}

class _PlanningPageState extends State<PlanningPage> {
  final _holiday = Get.find<HolidayApi>();
  PlanProgress _p = const PlanProgress(step: 1, steps: 3);
  String? _error;
  StreamSubscription<PlanProgress>? _sub;
  String? _jobKey;
  int _next = 1;

  static const _stepNames = ['Day-by-day plan & local events', 'Flights & hotels for your dates', 'Visa, food, transport & budget'];

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      if (_jobKey == null) {
        final (key, next, steps) = await _holiday.start(widget.inputs);
        _jobKey = key;
        _next = next;
        _p = PlanProgress(step: next, steps: steps);
      }
      _sub = _holiday.run(_jobKey!, _next, _p.steps).listen(
        (p) {
          if (!mounted) return;
          setState(() => _p = p);
          _next = p.step;
          if (p.done) _finish(p.tripId!);
        },
        onError: (Object e) {
          if (!mounted) return;
          setState(() => _error = e is ApiException && e.offline ? 'The connection was lost. Nestiy keeps going on the website; try again when you’re online.' : e.toString());
          if (e is ApiException && !e.offline) _jobKey = null;
        },
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _finish(int tripId) async {
    final repo = Get.find<TripRepository>();
    await repo.loadTrips().catchError((_) {});
    final title = repo.trips.where((t) => t.id == tripId).firstOrNull?.title ?? 'Your trip';
    Get.off(() => TripPage(tripId: tripId, title: title));
    showMessage('Your plan is ready and saved in My trips, here and on nestiy.com.');
  }

  @override
  Widget build(BuildContext context) {
    final steps = _p.steps;
    final pct = ((_p.step - 1) / steps).clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: AppColors.sky,
      appBar: AppBar(backgroundColor: AppColors.sky),
      body: _error != null
          ? NestiyMessage(pose: NestiyPose.oops, title: 'Nestiy hit a snag', text: _error, action: 'Try again', onAction: _start)
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
              children: [
                const Center(child: Nestiy(NestiyPose.thinking, size: 230)),
                Text('Nestiy is planning your trip…', textAlign: TextAlign.center, style: heading(25)),
                const SizedBox(height: 6),
                Text(_p.stage.isNotEmpty ? _p.stage : 'Usually 1–2 minutes in all', textAlign: TextAlign.center, style: body(15, color: AppColors.muted)),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(value: pct == 0 ? null : pct, minHeight: 12, backgroundColor: AppColors.card),
                ),
                const SizedBox(height: 6),
                Text('Step ${_p.step} of $steps', textAlign: TextAlign.center, style: body(13, color: AppColors.muted, weight: FontWeight.w800)),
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
                              if (i + 1 < _p.step || _p.done)
                                CircleAvatar(radius: 15, backgroundColor: AppColors.mint, child: Icon(Icons.check_rounded, size: 18, color: AppColors.mintText))
                              else if (i + 1 == _p.step)
                                SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, backgroundColor: AppColors.peach))
                              else
                                CircleAvatar(radius: 15, backgroundColor: AppColors.soft, child: Text('${i + 1}', style: body(13, color: AppColors.muted, weight: FontWeight.w900))),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  i < _stepNames.length ? _stepNames[i] : 'Step ${i + 1}',
                                  style: body(15, color: i + 1 > _p.step ? AppColors.muted : AppColors.ink, weight: i + 1 == _p.step ? FontWeight.w900 : FontWeight.w800),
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
                AppCard(
                  shadow: false,
                  child: Row(
                    children: [
                      Icon(Icons.notifications_none_rounded, color: AppColors.skyText),
                      const SizedBox(width: 10),
                      Expanded(child: Text('Keep the app open while Nestiy plans. The trip is saved in My trips here and on nestiy.com.', style: body(13, color: AppColors.muted))),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
