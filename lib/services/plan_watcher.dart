import 'dart:async';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import 'holiday_api.dart';

/// Waits for a plan while the app is in the background, and shows "Your trip is ready" when it
/// is. iOS doesn't let a backgrounded app run for minutes, so the phone itself downloads the
/// website's `holiday.php?action=wait` (a background download): its reply is complete only when
/// the plan is ready, and the download's notification tells the person.
class BackgroundWatch {
  BackgroundWatch(this.api, this.holiday);
  final ApiClient api;
  final HolidayApi holiday;

  static String _id(String jobKey) => 'plan-$jobKey';

  /// Asks once for permission to show notifications (when the first plan starts).
  Future<void> askPermission() async {
    try {
      final p = FileDownloader().permissions;
      if (await p.status(PermissionType.notifications) != PermissionStatus.granted) await p.request(PermissionType.notifications);
    } catch (_) {
      // no notifications: the app still shows the plan when it is opened again
    }
  }

  Future<void> start(String jobKey) async {
    try {
      final task = DownloadTask(
        taskId: _id(jobKey),
        url: holiday.waitUri(jobKey).toString(),
        headers: api.headers,
        filename: 'plan-$jobKey.json',
        directory: 'plans',
        baseDirectory: BaseDirectory.temporary,
        updates: Updates.status,
        retries: 2,
        allowPause: false,
      );
      FileDownloader().configureNotificationForTask(
        task,
        complete: const TaskNotification('Your trip is ready ✈️', 'Nestiy has finished planning. Tap to see your trip in My Holiday.'),
        error: const TaskNotification('Your trip plan', 'Open My Holiday to see how Nestiy is getting on with your trip.'),
      );
      await FileDownloader().enqueue(task);
    } catch (_) {
      // the app checks on the plan when it is opened again
    }
  }

  Future<void> cancel(String jobKey) async {
    try {
      await FileDownloader().cancelTaskWithId(_id(jobKey));
    } catch (_) {}
  }
}

/// The trip plan being made. The website makes it by itself (website 80), also while the app is
/// in the background; this follows its progress, runs the steps itself if the website can't, and
/// tells the person when the trip is ready.
class PlanWatcher extends GetxService with WidgetsBindingObserver {
  PlanWatcher(this.holiday, this.background, {this.pollEvery = const Duration(seconds: 3)});
  final HolidayApi holiday;
  final BackgroundWatch? background;

  /// How often the app asks the website how the plan is getting on (while it's on screen).
  final Duration pollEvery;

  static const _prefKey = 'nestiy-plan-job';
  static const _prefAuto = 'nestiy-plan-job-auto';

  /// The plan's progress (null: no plan is being made).
  final progress = Rxn<PlanProgress>();
  final error = RxnString();

  /// The finished trip, until someone shows it (PlanningPage, or the home screen's message).
  final ready = Rxn<PlanProgress>();

  /// True while PlanningPage is on screen (it shows the trip itself when it's ready).
  bool pageOpen = false;

  /// When the app last came back to the front (a plan ready just then opens straight away).
  DateTime? resumedAt;

  /// The website makes the plan by itself (website 80+), so the person can leave the app. With an
  /// older website the app runs each step, and iOS pauses it in the background: the plan only
  /// goes on while My Holiday is open.
  final runsOnWebsite = false.obs;

  String? _key;
  Timer? _timer;
  bool _foreground = true;
  bool _driving = false;
  StreamSubscription<PlanProgress>? _drive;

  bool get active => _key != null;

  /// Picks up a plan that was being made when the app was last closed.
  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    final prefs = await SharedPreferences.getInstance();
    _key = prefs.getString(_prefKey);
    runsOnWebsite.value = prefs.getBool(_prefAuto) ?? false;
    if (_key != null) {
      progress.value = const PlanProgress(step: 1, steps: 3);
      unawaited(_poll());
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _drive?.cancel();
    super.onClose();
  }

  /// Starts a plan. Throws [ApiException] if the website doesn't start it (terms, limits).
  Future<void> start(Map<String, dynamic> inputs) async {
    error.value = null;
    ready.value = null;
    final s = await holiday.start(inputs);
    runsOnWebsite.value = s.auto;
    await _remember(s.key);
    progress.value = PlanProgress(step: s.next, steps: s.steps, finished: s.finished);
    if (s.auto) {
      unawaited(background?.askPermission());
      _schedule();
    } else {
      _runSteps(s.next);
    }
  }

  /// "Try again" after a step failed.
  void retry() {
    if (_key == null) return;
    error.value = null;
    _runSteps(progress.value?.step ?? 1);
  }

  /// Stops following the plan (it may still finish on the website and appear in My trips).
  Future<void> forget() async {
    _timer?.cancel();
    await _drive?.cancel();
    _driving = false;
    if (_key != null) await background?.cancel(_key!);
    await _remember(null);
    progress.value = null;
    error.value = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _foreground = false;
      _timer?.cancel();
      // Only a website that makes plans by itself can finish one while the app is away.
      if (_key != null && error.value == null && runsOnWebsite.value) background?.start(_key!);
    } else if (state == AppLifecycleState.resumed && !_foreground) {
      _foreground = true;
      resumedAt = DateTime.now();
      if (_key != null) {
        background?.cancel(_key!);
        if (!_driving) unawaited(_poll());
      }
    }
  }

  void _schedule([Duration? wait]) {
    _timer?.cancel();
    if (_foreground && _key != null && !_driving) _timer = Timer(wait ?? pollEvery, _poll);
  }

  Future<void> _poll() async {
    final key = _key;
    if (key == null || _driving) return;
    try {
      final p = await holiday.job(key);
      if (key != _key) return;
      if (p.done) {
        await _finished(p);
        return;
      }
      progress.value = p;
      if (p.lastError != null) {
        error.value = p.lastError;
        return;
      }
      // Nothing is working on it (the website couldn't start the next step by itself): run it here.
      if (!p.busy && p.quietFor > 25) return _runSteps(p.step);
    } on ApiException catch (e) {
      if (!e.offline) {
        error.value = e.message;
        if (e.status == 404 || e.data?['status'] == 'error') await _remember(null);
        return;
      }
    }
    _schedule();
  }

  /// Runs the steps from the app, as before website 80 (each answer streams progress).
  void _runSteps(int from) {
    final key = _key;
    if (key == null) return;
    _timer?.cancel();
    _driving = true;
    _drive?.cancel();
    _drive = holiday
        .run(key, from, progress.value?.steps ?? 3)
        .listen(
          (p) {
            if (p.done) {
              _finished(p);
              return;
            }
            final old = progress.value;
            progress.value = PlanProgress(
              step: p.step,
              steps: p.steps,
              stage: p.stage.isNotEmpty ? p.stage : (old?.stage ?? ''),
              finished: p.finished.isNotEmpty ? p.finished : (old?.finished ?? const {}),
              busy: true,
            );
          },
          onError: (Object e) {
            _driving = false;
            if (e is ApiException && e.offline) {
              _schedule(pollEvery * 2);
            } else {
              error.value = e is ApiException ? e.message : '$e';
            }
          },
          onDone: () {
            if (!_driving) return;
            _driving = false;
            _schedule();
          },
        );
  }

  Future<void> _finished(PlanProgress p) async {
    _driving = false;
    _timer?.cancel();
    if (_key != null) await background?.cancel(_key!);
    await _remember(null);
    progress.value = p;
    ready.value = p;
  }

  Future<void> _remember(String? key) async {
    _key = key;
    final prefs = await SharedPreferences.getInstance();
    if (key == null) {
      await prefs.remove(_prefKey);
      await prefs.remove(_prefAuto);
    } else {
      await prefs.setString(_prefKey, key);
      await prefs.setBool(_prefAuto, runsOnWebsite.value);
    }
  }
}
