import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_holiday/api/api_client.dart';
import 'package:smart_holiday/services/holiday_api.dart';
import 'package:smart_holiday/services/plan_watcher.dart';

/// A website that makes the plan by itself ([auto]) or only when the app runs the steps.
class _Site extends HolidayApi {
  _Site({required this.auto}) : super(ApiClient());
  final bool auto;
  final finished = <int>{};
  bool busy = false;
  int quietFor = 0;
  final ran = <int>[];

  void finish(int s) => finished.add(s);
  bool get allDone => finished.containsAll([1, 2, 3]);

  @override
  Future<PlanStart> start(Map<String, dynamic> inputs) async => (key: 'job1234567890abcdef', next: 1, steps: 3, finished: <int>{}, auto: auto);

  @override
  Future<PlanProgress> job(String jobKey) async => allDone
      ? const PlanProgress(step: 3, steps: 3, tripId: 42, title: '7 days in Tokyo & Kyoto')
      : PlanProgress(step: [1, 2, 3].firstWhere((s) => !finished.contains(s)), steps: 3, finished: {...finished}, busy: busy, quietFor: quietFor);

  @override
  Stream<PlanProgress> run(String jobKey, int next, int steps) async* {
    for (var s = next; s <= 3; s++) {
      ran.add(s);
      finish(s);
      yield PlanProgress(step: s + 1, steps: 3, finished: {...finished});
    }
    yield const PlanProgress(step: 3, steps: 3, tripId: 42, title: '7 days in Tokyo & Kyoto');
  }
}

class _Background implements BackgroundWatch {
  final started = <String>[], cancelled = <String>[];
  @override
  Future<void> askPermission() async {}
  @override
  Future<void> start(String jobKey) async => started.add(jobKey);
  @override
  Future<void> cancel(String jobKey) async => cancelled.add(jobKey);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _until(bool Function() ok) async {
  for (var i = 0; i < 200 && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the website makes the plan by itself: the app follows it and gets the trip', () async {
    final site = _Site(auto: true)..busy = true;
    final w = PlanWatcher(site, _Background(), pollEvery: const Duration(milliseconds: 20));
    await w.init();
    await w.start({'destinations': ['Japan']});
    expect(w.active, isTrue);
    expect((await SharedPreferences.getInstance()).getString('nestiy-plan-job'), 'job1234567890abcdef');

    site.finish(1);
    await _until(() => w.progress.value?.finished.contains(1) ?? false);
    expect(w.progress.value!.working(2) && w.progress.value!.working(3), isTrue, reason: 'steps 2 and 3 run together');

    site
      ..finish(2)
      ..finish(3);
    await _until(() => w.ready.value != null);
    expect(w.ready.value!.tripId, 42);
    expect(w.active, isFalse);
    expect(site.ran, isEmpty, reason: 'the app ran no steps itself');
    expect((await SharedPreferences.getInstance()).getString('nestiy-plan-job'), isNull);
    w.onClose();
  });

  test('the website can’t run the steps by itself: the app runs them', () async {
    final site = _Site(auto: false);
    final bg = _Background();
    final w = PlanWatcher(site, bg, pollEvery: const Duration(milliseconds: 20));
    await w.init();
    await w.start({});
    expect(w.runsOnWebsite.value, isFalse);
    // in the background nothing would run the steps, so no "ready" notification is promised
    w.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(bg.started, isEmpty);
    w.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await _until(() => w.ready.value != null);
    expect(site.ran, [1, 2, 3]);
    expect(w.ready.value!.tripId, 42);
    w.onClose();
  });

  test('a plan that went quiet is carried on by the app', () async {
    final site = _Site(auto: true)
      ..finish(1)
      ..quietFor = 40;
    final w = PlanWatcher(site, _Background(), pollEvery: const Duration(milliseconds: 20));
    await w.init();
    await w.start({});
    await _until(() => w.ready.value != null);
    expect(site.ran, [2, 3]);
    w.onClose();
  });

  test('in the background the phone waits for the plan, and stops when the app is back', () async {
    final site = _Site(auto: true)..busy = true;
    final bg = _Background();
    final w = PlanWatcher(site, bg, pollEvery: const Duration(milliseconds: 20));
    await w.init();
    await w.start({});
    w.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(bg.started, ['job1234567890abcdef']);

    // the plan finishes while the app is away; coming back shows it straight away
    site
      ..finish(1)
      ..finish(2)
      ..finish(3);
    w.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(bg.cancelled, contains('job1234567890abcdef'));
    await _until(() => w.ready.value != null);
    expect(w.ready.value!.tripId, 42);
    expect(w.resumedAt, isNotNull);
    w.onClose();
  });

  test('a plan still being made when the app was closed is picked up again', () async {
    SharedPreferences.setMockInitialValues({'nestiy-plan-job': 'job1234567890abcdef'});
    final site = _Site(auto: true)
      ..finish(1)
      ..finish(2)
      ..finish(3);
    final w = PlanWatcher(site, _Background(), pollEvery: const Duration(milliseconds: 20));
    await w.init();
    await _until(() => w.ready.value != null);
    expect(w.ready.value!.tripId, 42);
    w.onClose();
  });

  test('signing out forgets the plan', () async {
    final site = _Site(auto: true)..busy = true;
    final bg = _Background();
    final w = PlanWatcher(site, bg, pollEvery: const Duration(milliseconds: 20));
    await w.init();
    await w.start({});
    await w.forget();
    expect(w.active, isFalse);
    expect(w.progress.value, isNull);
    expect(bg.cancelled, ['job1234567890abcdef']);
    w.onClose();
  });
}
