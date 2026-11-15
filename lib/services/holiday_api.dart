import 'dart:convert';
import 'dart:typed_data';

import '../api/api_client.dart';
import '../trips/models.dart';

/// Smart Holiday status: the monthly plan allowance and the terms to accept.
class HolidayStatus {
  HolidayStatus(this.json);
  final Map<String, dynamic> json;
  bool get configured => json['configured'] == true;
  String get termsVersion => asText(json['termsVersion']);
  bool get termsAccepted => json['termsAccepted'] == true;
  Map<String, dynamic> get quota => asMap(json['quota']);
  int get used => asNum(quota['used'])?.toInt() ?? 0;
  int? get limit => asNum(quota['limit'])?.toInt();
  int? get left => limit == null ? null : (limit! - used).clamp(0, limit!);
  List<String> get currencies => asStrings(json['currencies']).isEmpty ? const ['SGD', 'USD', 'EUR', 'GBP', 'AUD', 'NZD', 'MYR', 'IDR', 'THB', 'INR', 'JPY', 'CNY', 'HKD'] : asStrings(json['currencies']);
  Map<String, String> get amazonTags => asMap(asMap(json['shopping'])['amazonTags']).map((k, v) => MapEntry(k, '$v'));
}

/// Progress of a plan being made (the website runs it in three short steps: step 1, then steps
/// 2 and 3 at the same time, website 80).
class PlanProgress {
  const PlanProgress({
    required this.step,
    required this.steps,
    this.stage = '',
    this.finished = const {},
    this.busy = false,
    this.quietFor = 0,
    this.lastError,
    this.tripId,
    this.title = '',
    this.plan,
  });

  /// The lowest step that isn't finished.
  final int step;
  final int steps;
  final String stage;

  /// The steps that are finished.
  final Set<int> finished;

  /// The website is working on a step right now.
  final bool busy;

  /// Seconds since the website last made progress.
  final int quietFor;

  /// Why the last try of a step failed (it can be tried again).
  final String? lastError;

  /// Set when the plan is ready (it is saved in "My trips").
  final int? tripId;
  final String title;
  final Map<String, dynamic>? plan;
  bool get done => tripId != null;

  /// Finished steps, counting every step once the plan is ready.
  int get finishedCount => done ? steps : finished.where((s) => s <= steps).length;

  /// Whether [s] (1-based) is being worked on: step 1 first, then 2 and 3 together.
  bool working(int s) => !done && !finished.contains(s) && (s == 1 || finished.contains(1));
}

/// A plan just started: [auto] = the website runs the steps by itself (website 80).
typedef PlanStart = ({String key, int next, int steps, Set<int> finished, bool auto});

/// `api/holiday.php`: AI trip plans, saved trips and the travel checklist.
class HolidayApi {
  HolidayApi(this.api);
  final ApiClient api;

  Future<HolidayStatus> status() async => HolidayStatus(await api.get('holiday', 'status'));

  /// The public link of the shared globe picture, from the last [list] (null: not shared).
  String? shareUrl;

  Future<List<TripSummary>> list() async {
    final res = await api.get('holiday', 'list');
    shareUrl = res['shareUrl'] is String ? res['shareUrl'] as String : null;
    return [for (final t in asMaps(res['trips'])) TripSummary(t)];
  }

  /// Shares the globe picture (a PNG) with a public link, as on the website; returns the link.
  /// Sharing again replaces the earlier picture.
  Future<String> shareMap(Uint8List png, {required int trips, required int countries, required int cities, required int visited}) async {
    final r = await api.post('holiday', 'share_map', {
      'image': 'data:image/png;base64,${base64Encode(png)}',
      'stats': {'trips': trips, 'countries': countries, 'cities': cities, 'visited': visited},
    });
    return shareUrl = asText(r['url']);
  }

  /// Takes the public globe picture down.
  Future<void> unshareMap() async {
    await api.post('holiday', 'unshare_map', {});
    shareUrl = null;
  }

  Future<Trip> get(int id) async => Trip(asMap((await api.get('holiday', 'get', query: {'id': '$id'}))['trip']));

  Future<void> saveChecklist(int id, Map<String, dynamic> checklist) => api.post('holiday', 'checklist', {'id': id, 'checklist': checklist});

  Future<void> setVisited(int id, bool visited) => api.post('holiday', 'visited', {'id': id, 'visited': visited});

  Future<void> delete(int id) => api.post('holiday', 'delete', {'id': id});

  /// Renames the trip (website 60+). Returns the trip as saved.
  Future<Trip> rename(int id, String title) async => Trip(asMap((await api.post('holiday', 'edit', {'id': id, 'title': title}))['trip']));

  /// Changes a day's title; the website marks the day as edited until it is updated.
  Future<Trip> editDay(int id, int day, String title) async =>
      Trip(asMap((await api.post('holiday', 'edit', {'id': id, 'day': day, 'title': title}))['trip']));

  /// Plans the trip's days, places nearby and food again for a new theme (website 90); dates,
  /// cities, flights, hotels, costs and each day's stay and documents stay. Up to a few minutes.
  Future<Trip> retheme(int id, String theme) async =>
      Trip(asMap((await api.post('holiday', 'retheme', {'id': id, 'theme': theme}, const Duration(minutes: 4)))['trip']));

  /// Today's exchange rates for the trip (website 89).
  Future<TripFx> fx(int id) async => TripFx(asMap((await api.get('holiday', 'fx', query: {'id': '$id'}))['fx']));

  /// "Nestiy's shot" for a day (website 89): its popular photo spots, kept with the day; [refresh]
  /// looks again. Finding them and drawing Nestiy's pictures can take a minute.
  Future<Map<String, dynamic>> shots(int id, int day, {bool refresh = false}) async =>
      asMap((await api.post('holiday', 'shots', {'id': id, 'day': day, if (refresh) 'refresh': true}, const Duration(minutes: 3)))['shots']);

  /// A day's own details (website 88): where they stay that night ([stay]: null removes it) and the
  /// Travel Bag documents for the day ([docs]). Only the details given are changed.
  Future<Trip> dayInfo(int id, int day, {bool setStay = false, DayStay? stay, List<int>? docs}) async => Trip(
    asMap(
      (await api.post('holiday', 'day_info', {
        'id': id,
        'day': day,
        if (setStay) 'stay': stay?.toJson(),
        'docs': ?docs,
      }))['trip'],
    ),
  );

  /// "Update trip": the website's AI rewrites the day for its new title (up to a few minutes).
  Future<Trip> updateDay(int id, int day) async =>
      Trip(asMap((await api.post('holiday', 'update_day', {'id': id, 'day': day}, const Duration(minutes: 3)))['trip']));

  /// Starts a plan. [inputs] are the form's fields (see the website's `holiday_inputs()`).
  Future<PlanStart> start(Map<String, dynamic> inputs) async {
    final res = await api.post('holiday', 'plan', inputs);
    final steps = asMap(res['steps']).length;
    return (
      key: asText(res['jobKey']),
      next: asNum(res['next'])?.toInt() ?? 1,
      steps: steps == 0 ? 3 : steps,
      finished: _finished(res['done']),
      auto: res['auto'] == true,
    );
  }

  /// Where the plan has got to (also when the website makes it by itself).
  Future<PlanProgress> job(String jobKey) => _job(jobKey);

  /// The address the phone waits on in the background (website 80): its reply is complete only
  /// when the plan is ready.
  Uri waitUri(String jobKey) => api.uri('holiday', 'wait', {'key': jobKey});

  static Set<int> _finished(Object? v) => {for (final s in v is List ? v : const []) ?asNum(s)?.toInt()};

  /// Runs the plan's steps one after another, reporting progress. A lost connection is
  /// picked up again from the server's record of the job (it keeps working meanwhile).
  Stream<PlanProgress> run(String jobKey, int next, int steps) async* {
    var step = next;
    var lostConnection = 0;
    while (step <= steps) {
      yield PlanProgress(step: step, steps: steps);
      try {
        await for (final e in api.postStream('holiday', 'step', {'jobKey': jobKey, 'step': step})) {
          final d = e.data;
          switch (e.event) {
            case 'stage':
              yield PlanProgress(step: step, steps: steps, stage: asText(d['stage']));
            case 'error':
              throw ApiException(asText(d['error']).isEmpty ? 'My Holiday could not finish this step. Please try again.' : asText(d['error']));
            case 'done' || 'json':
              final status = asText(d['status']);
              if (status == 'done') {
                yield PlanProgress(step: steps, steps: steps, tripId: asNum(d['id'])?.toInt(), title: asText(asMap(d['plan'])['title']), plan: asMap(d['plan']));
                return;
              }
              if (status == 'busy') await Future<void>.delayed(const Duration(seconds: 5));
              step = asNum(d['next'])?.toInt() ?? step + 1;
              if (d['done'] != null) yield PlanProgress(step: step, steps: steps, finished: _finished(d['done']));
          }
        }
        lostConnection = 0;
      } on ApiException catch (e) {
        if (!e.offline || ++lostConnection > 6) rethrow;
        await Future<void>.delayed(Duration(seconds: 4 * lostConnection));
        final job = await _job(jobKey);
        if (job.done) {
          yield job;
          return;
        }
        step = job.step;
      }
    }
    // Every step ran but the "done" answer was lost: ask the server for the saved plan.
    final job = await _job(jobKey);
    if (job.done) yield job;
  }

  Future<PlanProgress> _job(String jobKey) async {
    final res = await api.get('holiday', 'job', query: {'key': jobKey});
    final plan = asMap(res['plan']);
    if (res['status'] == 'done') return PlanProgress(step: 3, steps: 3, tripId: asNum(res['id'])?.toInt(), title: asText(res['title']).isNotEmpty ? asText(res['title']) : asText(plan['title']), plan: plan);
    return PlanProgress(
      step: asNum(res['next'])?.toInt() ?? 1,
      steps: 3,
      stage: asText(res['stage']),
      finished: _finished(res['done']),
      busy: res['busy'] == true,
      quietFor: asNum(res['quietFor'])?.toInt() ?? 0,
      lastError: asText(res['lastError']).isEmpty ? null : asText(res['lastError']),
    );
  }
}

/// `api/bag.php`: the Travel Bag of each trip.
class BagApi {
  BagApi(this.api);
  final ApiClient api;

  Future<Bag> get(int tripId) async => Bag(await api.get('bag', 'get', query: {'trip': '$tripId'}));

  Future<BagGroup> saveGroup({required int tripId, int? id, required String name}) async =>
      BagGroup(asMap((await api.post('bag', 'group_save', {'trip': tripId, 'id': ?id, 'name': name}))['group']));

  Future<Map<String, dynamic>> deleteGroup(int id) async => asMap((await api.post('bag', 'group_delete', {'id': id}))['storage']);

  /// Adds a document; returns the new item and the account's storage.
  Future<(BagItem, Map<String, dynamic>)> add({
    required int tripId,
    required int groupId,
    required BagKind kind,
    String name = '',
    String? url,
    String? text,
    Uint8List? bytes,
    String? fileName,
  }) async {
    final res = await api.upload(
      'bag',
      'add',
      {'trip': '$tripId', 'group': '$groupId', 'kind': kind.name, 'name': name, 'url': ?url, 'text': ?text},
      fileField: kind == BagKind.file ? 'file' : null,
      bytes: bytes,
      fileName: fileName,
    );
    return (BagItem(asMap(res['item'])), asMap(res['storage']));
  }

  Future<(BagItem, Map<String, dynamic>)> update(int id, {String? name, int? groupId, String? url, String? text}) async {
    final res = await api.post('bag', 'update', {'id': id, 'name': ?name, 'group': ?groupId, 'url': ?url, 'text': ?text});
    return (BagItem(asMap(res['item'])), asMap(res['storage']));
  }

  Future<Map<String, dynamic>> delete(int id) async => asMap((await api.post('bag', 'delete', {'id': id}))['storage']);

  Future<Uint8List> file(int id) => api.bytes('bag', 'file', query: {'id': '$id'});
}
