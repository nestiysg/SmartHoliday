import 'dart:convert';
import 'dart:typed_data';

import 'package:smart_holiday/api/api_client.dart';
import 'package:smart_holiday/offline/trip_repository.dart' show defaultItemName;
import 'package:smart_holiday/services/holiday_api.dart';
import 'package:smart_holiday/trips/models.dart';

/// An in-memory Nestiy website for tests: trips, checklists and Travel Bags. Set [down] to
/// act as if the phone had no internet.
class FakeSite {
  bool down = false;
  int calls = 0;
  int _nextId = 100;

  final trips = <int, Map<String, dynamic>>{};
  final groups = <int, Map<String, dynamic>>{}; // id → {id, trip, name}
  final items = <int, Map<String, dynamic>>{}; // id → bag item json + trip
  final files = <int, Uint8List>{};

  void _check() {
    calls++;
    if (down) throw ApiException('offline', offline: true);
  }

  int addTrip(String title, {Map<String, dynamic>? plan}) {
    final id = _nextId++;
    trips[id] = {
      'id': id,
      'title': title,
      'createdAt': 1700000000000 + id,
      'visited': false,
      'inputs': {'adults': 2},
      'plan': plan != null ? jsonDecode(jsonEncode(plan)) : {'title': title, 'currency': 'SGD', 'trip': {'destinations': [title], 'days': 5, 'startDate': '2027-03-15', 'adults': 2}},
      'checklist': null,
    };
    return id;
  }

  int addGroup(int trip, String name) {
    final id = _nextId++;
    groups[id] = {'id': id, 'trip': trip, 'name': name};
    return id;
  }

  int addFile(int trip, int group, String name, List<int> bytes, {String mime = 'application/pdf'}) {
    final id = _nextId++;
    items[id] = {'id': id, 'trip': trip, 'groupId': group, 'kind': 'file', 'name': name, 'mime': mime, 'fileName': '$name.pdf', 'size': bytes.length, 'updatedAt': 1};
    files[id] = Uint8List.fromList(bytes);
    return id;
  }

  Map<String, dynamic> storage() => {'usedBytes': files.values.fold<int>(0, (n, b) => n + b.length), 'limitBytes': 10 * 1024 * 1024};

  Map<String, dynamic> bagJson(int trip) => {
    'trip': {'id': trip},
    'groups': [for (final g in groups.values.where((g) => g['trip'] == trip)) {'id': g['id'], 'name': g['name']}],
    'items': [for (final i in items.values.where((i) => i['trip'] == trip)) Map.of(i)..remove('trip')],
    'storage': storage(),
    'maxFileBytes': 1000,
  };
}

class FakeHolidayApi extends HolidayApi {
  FakeHolidayApi(this.site) : super(ApiClient());
  final FakeSite site;

  /// A plan the website makes by itself (website 80), on step 2 of 3.
  @override
  Future<PlanStart> start(Map<String, dynamic> inputs) async {
    site._check();
    return (key: 'fakejob0000000000001', next: 1, steps: 3, finished: <int>{}, auto: true);
  }

  @override
  Future<PlanProgress> job(String jobKey) async {
    site._check();
    return const PlanProgress(step: 2, steps: 3, finished: {1}, busy: true, stage: 'Flights and hotels');
  }

  @override
  Future<List<TripSummary>> list() async {
    site._check();
    return [for (final t in site.trips.values) Trip(jsonDecode(jsonEncode(t)) as Map<String, dynamic>).toSummary(bagItems: site.items.values.where((i) => i['trip'] == t['id']).length)];
  }

  @override
  Future<Trip> get(int id) async {
    site._check();
    final t = site.trips[id];
    if (t == null) throw ApiException('Trip not found.', status: 404);
    return Trip(jsonDecode(jsonEncode(t)) as Map<String, dynamic>);
  }

  @override
  Future<void> saveChecklist(int id, Map<String, dynamic> checklist) async {
    site._check();
    site.trips[id]!['checklist'] = jsonDecode(jsonEncode(checklist));
  }

  @override
  Future<void> setVisited(int id, bool visited) async {
    site._check();
    site.trips[id]!['visited'] = visited;
  }

  @override
  Future<void> delete(int id) async {
    site._check();
    site.trips.remove(id);
  }

  /// The globe pictures shared, as the website's map_shares.
  final shared = <Uint8List>[];

  @override
  Future<String> shareMap(Uint8List png, {required int trips, required int countries, required int cities, required int visited}) async {
    site._check();
    shared.add(png);
    return shareUrl = 'https://www.nestiy.com/api/holiday.php?action=map&s=abc123';
  }

  @override
  Future<void> unshareMap() async {
    site._check();
    shareUrl = null;
  }

  @override
  Future<Trip> rename(int id, String title) async {
    site._check();
    final t = site.trips[id]!;
    t['title'] = title;
    t['plan'] = {...(t['plan'] as Map? ?? {}), 'title': title};
    return get(id);
  }

  @override
  Future<Trip> editDay(int id, int day, String title) async {
    site._check();
    final d = _day(id, day);
    if (d['title'] != title) {
      d['title'] = title;
      d['edited'] = true;
    }
    return get(id);
  }

  /// As the website (website 88): only the trip's own Travel Bag documents are kept.
  @override
  Future<Trip> dayInfo(int id, int day, {bool setStay = false, DayStay? stay, List<int>? docs}) async {
    site._check();
    final d = _day(id, day);
    if (setStay) {
      if (stay == null) {
        d.remove('stay');
      } else {
        d['stay'] = stay.toJson();
      }
    }
    if (docs != null) {
      final ok = [for (final x in docs) if (site.items[x]?['trip'] == id) x];
      if (ok.isEmpty) {
        d.remove('docs');
      } else {
        d['docs'] = ok;
      }
    }
    dayInfoCalls++;
    return get(id);
  }

  int dayInfoCalls = 0;

  /// Today's rates (website 89): Singapore dollars against the yen.
  @override
  Future<TripFx> fx(int id) async {
    site._check();
    return TripFx({
      'base': 'SGD',
      'rates': [
        {'currency': 'JPY', 'country': 'Japan', 'rate': 112.85},
      ],
      'updatedAt': 1794000000,
      'source': 'ExchangeRate-API',
      'sourceUrl': 'https://www.exchangerate-api.com',
    });
  }

  /// "Nestiy's shot" as the website in test mode: kept with the day; pictures are left out.
  @override
  Future<Map<String, dynamic>> shots(int id, int day, {bool refresh = false}) async {
    site._check();
    final d = _day(id, day);
    if (d['shots'] == null || refresh) {
      shotLookups++;
      d['shots'] = {
        'madeAt': '2026-11-14',
        'spots': [
          {
            'name': 'Kaminarimon Gate',
            'place': 'Kaminarimon, Asakusa, Tokyo',
            'why': 'The giant red lantern, the shot everyone wants in Asakusa.',
            'bestTime': 'Before 8am, soft morning light and no crowds',
            'standWhere': 'Across the street at the crossing, facing the gate',
            'angle': 'Low, looking up so the lantern fills the top of the frame',
            'pose': 'Walking towards the gate, looking back over your shoulder',
            'tip': 'Wait for the lights to change and shoot through the gap.',
            'search': 'Kaminarimon lantern photo',
            'nestiyPose': 'hello',
            'image': null,
          },
          {
            'name': 'Sumida River with Skytree',
            'place': 'Sumida Park, Asakusa, Tokyo',
            'why': 'Tokyo Skytree rising behind the river, a local favourite at sunset.',
            'bestTime': 'Golden hour, about 30 minutes before sunset',
            'standWhere': 'On Azuma Bridge, west side',
            'angle': 'Eye level, the river leading to the tower',
            'pose': 'Leaning on the railing, side on',
            'tip': '',
            'search': 'Azuma Bridge Skytree photo',
            'nestiyPose': 'celebrate',
            'image': null,
          },
        ],
      };
    }
    return Map<String, dynamic>.from(d['shots'] as Map);
  }

  int shotLookups = 0;

  /// As the website in test mode (website 90): each day is planned again for the theme; the
  /// traveller's own details for a day stay.
  @override
  Future<Trip> retheme(int id, String theme) async {
    site._check();
    final plan = site.trips[id]!['plan'] as Map;
    (plan['trip'] as Map)['theme'] = theme;
    for (final d in (plan['itinerary'] as List).cast<Map<String, dynamic>>()) {
      d['title'] = '${theme[0].toUpperCase()}${theme.substring(1)} day in ${d['city']}';
      d['morning'] = 'A $theme morning.';
      d.remove('shots');
    }
    return get(id);
  }

  /// As the website in test mode (NESTIY_HOLIDAY_MOCK): the day is rewritten for its title.
  @override
  Future<Trip> updateDay(int id, int day) async {
    site._check();
    final d = _day(id, day);
    final title = d['title'];
    d
      ..clear()
      ..addAll({'day': day, 'title': title, 'morning': 'Morning for “$title”.', 'afternoon': 'Afternoon for “$title”.', 'evening': 'Evening for “$title”.', 'tip': 'A tip for “$title”.'});
    return get(id);
  }

  Map<String, dynamic> _day(int id, int day) {
    final plan = site.trips[id]!['plan'] as Map;
    final days = (plan['itinerary'] as List).cast<Map<String, dynamic>>();
    return days.firstWhere((d) => d['day'] == day);
  }
}

class FakeBagApi extends BagApi {
  FakeBagApi(this.site) : super(ApiClient());
  final FakeSite site;

  @override
  Future<Bag> get(int tripId) async {
    site._check();
    return Bag(site.bagJson(tripId));
  }

  @override
  Future<BagGroup> saveGroup({required int tripId, int? id, required String name}) async {
    site._check();
    if (id != null) {
      site.groups[id]!['name'] = name;
      return BagGroup({'id': id, 'name': name});
    }
    final g = site.addGroup(tripId, name);
    return BagGroup({'id': g, 'name': name});
  }

  @override
  Future<Map<String, dynamic>> deleteGroup(int id) async {
    site._check();
    site.groups.remove(id);
    site.items.removeWhere((_, i) => i['groupId'] == id);
    return site.storage();
  }

  @override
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
    site._check();
    if (!site.groups.containsKey(groupId)) throw ApiException('That group no longer exists.', status: 404);
    if (bytes != null && bytes.length > 500) throw ApiException('Your Free plan includes 10 MB of storage.', status: 402, code: 'plan_limit');
    final id = site._nextId++;
    site.items[id] = {
      'id': id,
      'trip': tripId,
      'groupId': groupId,
      'kind': kind.name,
      'name': name.isEmpty ? defaultItemName(kind, url: url, text: text, fileName: fileName) : name,
      'mime': kind == BagKind.file ? 'application/pdf' : null,
      'fileName': fileName,
      'url': url,
      'text': text,
      'size': bytes?.length ?? 0,
      'updatedAt': 2,
    };
    if (bytes != null) site.files[id] = bytes;
    return (BagItem(Map.of(site.items[id]!)..remove('trip')), site.storage());
  }

  @override
  Future<(BagItem, Map<String, dynamic>)> update(int id, {String? name, int? groupId, String? url, String? text}) async {
    site._check();
    final i = site.items[id]!;
    if (name != null) i['name'] = name;
    if (groupId != null) i['groupId'] = groupId;
    if (url != null) i['url'] = url;
    if (text != null) i['text'] = text;
    return (BagItem(Map.of(i)..remove('trip')), site.storage());
  }

  @override
  Future<Map<String, dynamic>> delete(int id) async {
    site._check();
    site.items.remove(id);
    site.files.remove(id);
    return site.storage();
  }

  @override
  Future<Uint8List> file(int id) async {
    site._check();
    return site.files[id]!;
  }
}
