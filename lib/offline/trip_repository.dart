import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:get/get.dart';

import '../api/api_client.dart';
import '../checklist/checklist_builder.dart';
import '../services/holiday_api.dart';
import '../trips/models.dart';
import 'offline_store.dart';

/// A trip kept on the phone.
class OfflineInfo {
  const OfflineInfo({required this.savedAt, required this.bytes});
  final DateTime savedAt;
  final int bytes;
}

/// A problem with the trip, explained in plain words (e.g. "you're offline").
class TripException implements Exception {
  const TripException(this.message, {this.offline = false});
  final String message;
  final bool offline;
  @override
  String toString() => message;
}

/// Where the screens get trips, plans, checklists and Travel Bags from.
///
/// Every trip is either **online** (the default: it lives on the Nestiy website and the
/// phone keeps nothing) or **offline** (everything is downloaded: the plan, the checklist
/// and every Travel Bag document, so it works with no internet). An offline trip is still
/// saved on the website too: changes made on the phone are kept in an outbox and sent as
/// soon as there is internet, and changes made on the website are picked up when the trip
/// is opened online. Making the trip online again sends anything still waiting, then
/// deletes the phone's copy and gives the space back.
class TripRepository extends GetxService {
  TripRepository({required this.holiday, required this.bags, required this.store, required this.tempDir});

  final HolidayApi holiday;
  final BagApi bags;
  final OfflineStore store;

  /// Where online trips' documents are put while they are being looked at.
  final Future<Directory> Function() tempDir;

  /// "My trips".
  final trips = <TripSummary>[].obs;

  /// Trips kept on the phone.
  final offline = <int, OfflineInfo>{}.obs;

  /// Trips being downloaded or uploaded: id → progress (0–1).
  final busy = <int, double>{}.obs;

  /// Whether the Nestiy server could be reached last time the app tried.
  final online = true.obs;

  /// Changes made without internet that are waiting to be sent, by trip.
  final pending = <int, int>{}.obs;

  /// Changes the website refused (for example a full storage), to tell the person.
  final problems = <String>[].obs;

  /// Bumped whenever a kept trip changes on the phone, so open screens reload.
  final revision = 0.obs;

  /// Temporary ids of things made offline → the ids the website gave them once sent.
  final sentIds = <int, int>{};

  Future<void>? _flushing;

  bool isOffline(int id) => offline.containsKey(id);
  int pendingFor(int id) => pending[id] ?? 0;
  int get offlineBytes => offline.values.fold(0, (n, i) => n + i.bytes);

  /// Reads what the phone keeps. Call once before the screens are built.
  Future<void> init() async {
    await clearOpenedFiles();
    await _loadIndex();
    await _countPending(await store.readOutbox());
    trips.assignAll(await _cachedTrips());
  }

  /// The downloads belong to one account: another account signing in removes them.
  Future<void> ensureOwner(int userId) async {
    final owner = await store.owner();
    if (owner != null && owner != userId) await wipe();
    await store.setOwner(userId);
  }

  /// Removes every download and waiting change (signing out).
  Future<void> wipe() async {
    await store.wipe();
    offline.clear();
    pending.clear();
    trips.clear();
    problems.clear();
    revision.value++;
  }

  /// Called when the phone's connection comes back.
  Future<void> connectionChanged(bool connected) async {
    await clearOpenedFiles();
    if (!connected) {
      online.value = false;
      return;
    }
    await flush();
    if (online.value) {
      for (final id in offline.keys.toList()) {
        await refreshOfflineTrip(id).catchError((_) {});
      }
    }
  }

  /* ---------------- reading ---------------- */

  /// Loads "My trips" from the website, or the last list (and the kept trips) when offline.
  Future<void> loadTrips() async {
    try {
      final list = await _net(holiday.list);
      trips.assignAll(list);
      await store.writeList([for (final t in list) t.json]);
      // A trip deleted on the website goes from the phone too. (The website lists the latest
      // 100 trips, so with a full list an older kept trip may simply not be in it.)
      final ids = list.map((t) => t.id).toSet();
      for (final id in offline.keys.where((id) => list.length < 100 && !ids.contains(id) && pendingFor(id) == 0).toList()) {
        await store.deleteTrip(id);
        offline.remove(id);
      }
    } on TripException catch (e) {
      trips.assignAll(await _cachedTrips());
      if (!e.offline) rethrow;
    }
  }

  /// One trip with its plan and checklist.
  Future<Trip> trip(int id) async {
    if (isOffline(id)) {
      final local = await store.readTrip(id);
      if (local != null) return Trip(local);
    }
    try {
      return await _net(() => holiday.get(id));
    } on TripException catch (e) {
      if (e.offline) throw const TripException('This trip isn’t on your phone. Connect to the internet, or make it available offline next time.', offline: true);
      rethrow;
    }
  }

  /// The trip's Travel Bag.
  Future<Bag> bag(int id) async {
    if (isOffline(id)) {
      final local = await store.readBag(id);
      if (local != null) return Bag(local);
    }
    try {
      return await _net(() => bags.get(id));
    } on TripException catch (e) {
      if (e.offline) throw const TripException('This Travel Bag isn’t on your phone. Connect to the internet, or make the trip available offline.', offline: true);
      rethrow;
    }
  }

  /// A document's contents: the phone's copy (decrypted), or fetched from the website.
  Future<Uint8List> bytes(int tripId, BagItem item) async {
    final rel = item.localFile;
    if (rel != null) {
      final local = await store.readFile(tripId, rel);
      if (local != null) return local;
    }
    return _net(() => bags.file(item.id));
  }

  /// A document as a file another app can open (the PDF viewer, the share sheet).
  ///
  /// It is a short-lived plain copy in the app's cache; [clearOpenedFiles] removes these
  /// copies when the app starts and every time it comes back to the front.
  Future<File> file(int tripId, BagItem item) async {
    final data = await bytes(tripId, item);
    final dir = Directory('${(await tempDir()).path}/opened');
    await dir.create(recursive: true);
    final safe = item.name.replaceAll(RegExp(r'[^\w .-]+'), '_').trim();
    final f = File('${dir.path}/${safe.isEmpty ? 'document' : safe}${_ext(item.mime, item.fileName)}');
    await f.writeAsBytes(data, flush: true);
    return f;
  }

  /// Removes the plain copies made by [file].
  Future<void> clearOpenedFiles() async {
    try {
      final dir = Directory('${(await tempDir()).path}/opened');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {
      // A viewer may still hold a file open; the next clean-up gets it.
    }
  }

  /* ---------------- offline / online ---------------- */

  /// Downloads everything for the trip: the plan and checklist, the Travel Bag and its files.
  Future<void> makeOffline(int id) async {
    if (isOffline(id) || busy.containsKey(id)) return;
    busy[id] = 0;
    try {
      final t = await _net(() => holiday.get(id));
      final b = await _net(() => bags.get(id));
      final files = b.items.where((i) => i.kind == BagKind.file).toList();
      final items = asMaps(b.json['items']);
      for (var n = 0; n < files.length; n++) {
        final it = files[n];
        final bytes = await _net(() => bags.file(it.id));
        final rel = await store.writeFile(id, '${it.id}${_ext(it.mime, it.fileName)}', bytes);
        items.firstWhere((x) => x['id'] == it.id)['localFile'] = rel;
        busy[id] = (n + 1) / (files.length + 1);
      }
      await store.writeTrip(id, t.json);
      await store.writeBag(id, {...b.json, 'items': items});
      await store.markSaved(id, title: t.title);
      await _loadIndex();
    } catch (_) {
      await store.deleteTrip(id); // nothing half-downloaded is left behind
      rethrow;
    } finally {
      busy.remove(id);
    }
  }

  /// Sends what is waiting, then removes the phone's copy (the trip stays on the website).
  Future<void> makeOnline(int id) async {
    if (!isOffline(id) || busy.containsKey(id)) return;
    busy[id] = 0;
    try {
      if (pendingFor(id) > 0) {
        await flush();
        if (pendingFor(id) > 0) {
          throw TripException(
            online.value
                ? 'Some changes on this trip couldn’t be sent yet. Please try again in a moment.'
                : 'You have changes on this trip that aren’t on the Nestiy website yet. Connect to the internet so they can be sent first.',
            offline: !online.value,
          );
        }
      }
      await store.deleteTrip(id);
      offline.remove(id);
      revision.value++;
    } finally {
      busy.remove(id);
    }
  }

  /// Picks up changes made on the website for a kept trip (after sending the phone's own).
  Future<void> refreshOfflineTrip(int id) async {
    if (!isOffline(id) || busy.containsKey(id)) return;
    await flush();
    if (!online.value || pendingFor(id) > 0) return;
    final Trip t;
    final Bag b;
    try {
      t = await _net(() => holiday.get(id));
      b = await _net(() => bags.get(id));
    } on TripException {
      return;
    }
    final old = {for (final i in Bag(await store.readBag(id) ?? {}).items) i.id: i};
    final items = asMaps(b.json['items']);
    final keep = <String>{};
    for (final x in items) {
      final it = BagItem(x);
      if (it.kind != BagKind.file) continue;
      final before = old[it.id];
      final rel = before?.localFile;
      if (rel != null && before!.size == it.size && await store.hasFile(id, rel)) {
        x['localFile'] = rel;
      } else {
        try {
          x['localFile'] = await store.writeFile(id, '${it.id}${_ext(it.mime, it.fileName)}', await _net(() => bags.file(it.id)));
        } on TripException {
          return; // try again next time; the old copy stays as it was
        }
      }
      keep.add(x['localFile'] as String);
    }
    // Items that could not be uploaded stay on the phone so the person can see them.
    for (final it in old.values.where((i) => i.pending)) {
      items.insert(0, it.json);
      if (it.localFile != null) keep.add(it.localFile!);
    }
    for (final it in old.values) {
      final rel = it.localFile;
      if (rel != null && !keep.contains(rel)) await store.deleteFile(id, rel);
    }
    await store.writeTrip(id, t.json);
    await store.writeBag(id, {...b.json, 'items': items});
    await store.markSaved(id, title: t.title);
    await _loadIndex();
    revision.value++;
  }

  /* ---------------- changes ---------------- */

  Future<void> saveChecklist(int id, ChecklistState st) async {
    final json = st.toJson();
    if (!isOffline(id)) return _net(() => holiday.saveChecklist(id, json));
    final t = await store.readTrip(id) ?? {};
    t['checklist'] = json;
    await store.writeTrip(id, t);
    await _enqueue({'op': 'checklist', 'trip': id, 'checklist': json});
  }

  Future<void> setVisited(int id, bool visited) async {
    if (isOffline(id)) {
      final t = await store.readTrip(id) ?? {};
      t['visited'] = visited;
      await store.writeTrip(id, t);
      await _enqueue({'op': 'visited', 'trip': id, 'visited': visited});
    } else {
      await _net(() => holiday.setVisited(id, visited));
    }
    final i = trips.indexWhere((t) => t.id == id);
    if (i >= 0) trips[i] = TripSummary({...trips[i].json, 'visited': visited});
  }

  /// Renames the trip (on the website too).
  Future<Trip> renameTrip(int id, String title) async {
    final Trip t;
    if (isOffline(id)) {
      final j = await store.readTrip(id) ?? {};
      j['title'] = title;
      j['plan'] = {...asMap(j['plan']), 'title': title};
      await store.writeTrip(id, j);
      await store.markSaved(id, title: title);
      await _enqueue({'op': 'rename', 'trip': id, 'title': title});
      t = Trip(j);
    } else {
      t = await _net(() => holiday.rename(id, title));
    }
    final i = trips.indexWhere((x) => x.id == id);
    if (i >= 0) trips[i] = TripSummary({...trips[i].json, 'title': title});
    await store.writeList([for (final x in trips) x.json]);
    return t;
  }

  /// Changes the title of day number [day]. The day stays marked as edited until
  /// [updateDay] rewrites it for the new title.
  Future<Trip> editDayTitle(int id, int day, String title) async {
    if (!isOffline(id)) return _net(() => holiday.editDay(id, day, title));
    final j = await store.readTrip(id) ?? {};
    final plan = asMap(j['plan']);
    final days = asMaps(plan['itinerary']);
    final i = dayIndex(days, day);
    if (i >= 0 && asText(days[i]['title']) != title) {
      days[i] = {...days[i], 'title': title, 'edited': true};
      j['plan'] = {...plan, 'itinerary': days};
      await store.writeTrip(id, j);
      await _enqueue({'op': 'day_title', 'trip': id, 'day': day, 'title': title});
    }
    return Trip(j);
  }

  /// A new theme for the trip: Nestiy plans its days again (needs internet). An offline trip sends
  /// what is waiting first and keeps the new plan on the phone.
  Future<Trip> retheme(int id, String theme) async {
    if (isOffline(id)) {
      await flush();
      if (!online.value) throw const TripException('Changing the theme needs internet. Try again when you’re online.', offline: true);
      if (pendingFor(id) > 0) throw const TripException('Some changes on this trip couldn’t be sent yet. Please try again in a moment.');
    }
    final t = await _net(() => holiday.retheme(id, theme));
    if (isOffline(id)) {
      await store.writeTrip(id, t.json);
      await store.markSaved(id, title: t.title);
      await _loadIndex();
    }
    revision.value++;
    return t;
  }

  /// "Nestiy's shot" for day [day]: kept with the day once found. Needs internet the first time;
  /// an offline trip keeps them on the phone.
  Future<Map<String, dynamic>> dayShots(int id, int day, {bool refresh = false}) async {
    Map<String, dynamic>? kept;
    if (isOffline(id)) {
      final j = await store.readTrip(id);
      final days = asMaps(asMap(j?['plan'])['itinerary']);
      final i = dayIndex(days, day);
      if (i >= 0 && asMaps(asMap(days[i]['shots'])['spots']).isNotEmpty) kept = asMap(days[i]['shots']);
      if (kept != null && !refresh) return kept;
    }
    final Map<String, dynamic> shots;
    try {
      shots = await _net(() => holiday.shots(id, day, refresh: refresh));
    } on TripException catch (e) {
      if (e.offline && kept != null) return kept;
      rethrow;
    }
    if (isOffline(id)) {
      final j = await store.readTrip(id) ?? {};
      final plan = asMap(j['plan']);
      final days = asMaps(plan['itinerary']);
      final i = dayIndex(days, day);
      if (i >= 0) {
        days[i] = {...days[i], 'shots': shots};
        await store.writeTrip(id, {...j, 'plan': {...plan, 'itinerary': days}});
      }
    }
    return shots;
  }

  /// Sets where the traveller stays on day [day] ([setStay]; [stay] null removes it) and/or the
  /// Travel Bag documents linked to the day ([docs]). Offline trips keep it on the phone and send
  /// it later; a document added offline is linked by its temporary id until it is sent.
  Future<Trip> setDayInfo(int id, int day, {bool setStay = false, DayStay? stay, List<int>? docs}) async {
    if (!isOffline(id)) return _net(() => holiday.dayInfo(id, day, setStay: setStay, stay: stay, docs: docs));
    final j = await store.readTrip(id) ?? {};
    final plan = asMap(j['plan']);
    final days = asMaps(plan['itinerary']);
    final i = dayIndex(days, day);
    if (i < 0) throw const TripException('That day isn’t in this trip.');
    final d = {...days[i]};
    if (setStay) {
      if (stay == null) {
        d.remove('stay');
      } else {
        d['stay'] = stay.toJson();
      }
    }
    if (docs != null) {
      if (docs.isEmpty) {
        d.remove('docs');
      } else {
        d['docs'] = docs;
      }
    }
    days[i] = d;
    j['plan'] = {...plan, 'itinerary': days};
    await store.writeTrip(id, j);
    await _enqueue({'op': 'day_info', 'trip': id, 'day': day, if (setStay) 'stay': stay?.toJson(), if (setStay) 'setStay': true, 'docs': ?docs});
    revision.value++;
    return Trip(j);
  }

  /// "Update trip": Nestiy rewrites day number [day] for its new title. Needs internet.
  Future<Trip> updateDay(int id, int day) async {
    if (isOffline(id)) {
      await flush();
      if (!online.value) throw const TripException('Updating a day needs internet. Your new title is saved; press Update trip again when you’re online.', offline: true);
      if (pendingFor(id) > 0) throw const TripException('Some changes on this trip couldn’t be sent yet. Please try again in a moment.');
    }
    final t = await _net(() => holiday.updateDay(id, day));
    if (isOffline(id)) {
      await store.writeTrip(id, t.json);
      await store.markSaved(id, title: t.title);
      await _loadIndex();
    }
    return t;
  }

  /// The public link of the shared globe picture (null: not shared).
  String? get globeShareUrl => holiday.shareUrl;

  /// Shares the globe picture with a public link, as on the website (needs internet).
  Future<String> shareGlobe(Uint8List png, {required int trips, required int countries, required int cities, required int visited}) =>
      _net(() => holiday.shareMap(png, trips: trips, countries: countries, cities: cities, visited: visited));

  /// Takes the public globe picture down (needs internet).
  Future<void> unshareGlobe() => _net(holiday.unshareMap);

  /// Deletes the trip and its Travel Bag everywhere (needs internet).
  Future<void> deleteTrip(int id) async {
    await _net(() => holiday.delete(id));
    await store.deleteTrip(id);
    offline.remove(id);
    final ops = (await store.readOutbox()).where((o) => o['trip'] != id).toList();
    await store.writeOutbox(ops);
    await _countPending(ops);
    trips.removeWhere((t) => t.id == id);
    await store.writeList([for (final t in trips) t.json]);
  }

  /// Creates a group ([id] null) or renames one.
  Future<Bag> saveGroup(int tripId, {int? id, required String name}) async {
    if (!isOffline(tripId)) {
      await _net(() => bags.saveGroup(tripId: tripId, id: id, name: name));
      return bag(tripId);
    }
    return _editBag(tripId, (b) async {
      final groups = asMaps(b['groups']);
      if (id == null) {
        final temp = _tempId();
        groups.add({'id': temp, 'name': name});
        b['groups'] = groups;
        return {'op': 'group_save', 'trip': tripId, 'id': temp, 'name': name};
      }
      for (final g in groups) {
        if (g['id'] == id) g['name'] = name;
      }
      b['groups'] = groups;
      return {'op': 'group_save', 'trip': tripId, 'id': id, 'name': name};
    });
  }

  /// Deletes a group and everything in it.
  Future<Bag> deleteGroup(int tripId, int groupId) async {
    if (!isOffline(tripId)) {
      await _net(() => bags.deleteGroup(groupId));
      return bag(tripId);
    }
    return _editBag(tripId, (b) async {
      b['groups'] = asMaps(b['groups']).where((g) => g['id'] != groupId).toList();
      final items = asMaps(b['items']);
      for (final it in items.where((x) => x['groupId'] == groupId)) {
        if (it['localFile'] is String) await store.deleteFile(tripId, it['localFile'] as String);
      }
      b['items'] = items.where((x) => x['groupId'] != groupId).toList();
      return {'op': 'group_delete', 'trip': tripId, 'id': groupId};
    });
  }

  /// Adds a PDF or photo ([bytes]), a link ([url]) or a note ([text]) to a group.
  Future<Bag> addItem(int tripId, int groupId, BagKind kind, {String name = '', String? url, String? text, Uint8List? bytes, String? fileName, String? mime}) async {
    if (!isOffline(tripId)) {
      await _net(() => bags.add(tripId: tripId, groupId: groupId, kind: kind, name: name, url: url, text: text, bytes: bytes, fileName: fileName));
      return bag(tripId);
    }
    final local = await store.readBag(tripId);
    final maxFile = Bag(local ?? {}).maxFileBytes;
    if (bytes != null && bytes.length > maxFile) throw TripException('That file is too big. The largest file is ${formatBytes(maxFile)}.');
    return _editBag(tripId, (b) async {
      final temp = _tempId();
      String? rel;
      if (kind == BagKind.file && bytes != null) rel = await store.writeFile(tripId, 'new$temp${_ext(mime ?? '', fileName ?? '')}', bytes);
      final now = DateTime.now().millisecondsSinceEpoch;
      final items = asMaps(b['items']);
      items.insert(0, {
        'id': temp,
        'groupId': groupId,
        'kind': kind.name,
        'name': name.trim().isNotEmpty ? name.trim() : defaultItemName(kind, url: url, text: text, fileName: fileName),
        'mime': mime,
        'fileName': fileName,
        'url': url,
        'text': kind == BagKind.text ? text : null,
        'size': bytes?.length ?? (url ?? text ?? '').length,
        'createdAt': now,
        'updatedAt': now,
        'localFile': ?rel,
      });
      b['items'] = items;
      return {'op': 'add', 'trip': tripId, 'id': temp, 'group': groupId, 'kind': kind.name, 'name': name.trim(), 'url': ?url, 'text': ?text, 'file': ?rel, 'fileName': ?fileName};
    });
  }

  /// Renames a document, moves it to another group or changes a link or note.
  Future<Bag> updateItem(int tripId, int itemId, {String? name, int? groupId, String? url, String? text}) async {
    if (!isOffline(tripId)) {
      await _net(() => bags.update(itemId, name: name, groupId: groupId, url: url, text: text));
      return bag(tripId);
    }
    return _editBag(tripId, (b) async {
      final items = asMaps(b['items']);
      for (final it in items.where((x) => x['id'] == itemId)) {
        if (name != null) it['name'] = name;
        if (groupId != null) it['groupId'] = groupId;
        if (url != null) it['url'] = url;
        if (text != null) it['text'] = text;
        it['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
      }
      b['items'] = items;
      return {'op': 'update', 'trip': tripId, 'id': itemId, 'name': ?name, 'group': ?groupId, 'url': ?url, 'text': ?text};
    });
  }

  Future<Bag> deleteItem(int tripId, int itemId) async {
    if (!isOffline(tripId)) {
      await _net(() => bags.delete(itemId));
      return bag(tripId);
    }
    return _editBag(tripId, (b) async {
      final items = asMaps(b['items']);
      for (final it in items.where((x) => x['id'] == itemId)) {
        if (it['localFile'] is String) await store.deleteFile(tripId, it['localFile'] as String);
      }
      b['items'] = items.where((x) => x['id'] != itemId).toList();
      return {'op': 'delete', 'trip': tripId, 'id': itemId};
    });
  }

  /* ---------------- sending what is waiting ---------------- */

  /// Sends the changes made without internet, oldest first.
  Future<void> flush() => _flushing ??= _flush().whenComplete(() => _flushing = null);

  Future<void> _flush() async {
    var ops = await store.readOutbox();
    final touched = <int>{};
    while (ops.isNotEmpty) {
      final op = ops.first;
      final tripId = (op['trip'] as num).toInt();
      try {
        final (from, to) = await _send(op);
        online.value = true;
        ops = ops.sublist(1);
        if (from != null && to != null) {
          sentIds[from] = to;
          ops = [for (final o in ops) _renumber(o, from, to)];
          await _renumberLocal(tripId, from, to);
        }
      } on ApiException catch (e) {
        if (e.offline) {
          online.value = false;
          break;
        }
        // The website refused it (e.g. storage full, or deleted on the website meanwhile).
        ops = ops.sublist(1);
        problems.add(_describe(op, e.message));
        if (op['op'] == 'add') await _markFailed(tripId, (op['id'] as num).toInt(), e.message);
      }
      touched.add(tripId);
      await store.writeOutbox(ops);
    }
    await _countPending(ops);
    for (final id in touched.where(isOffline)) {
      final t = await store.readTrip(id);
      await store.markSaved(id, title: asText(t?['title']));
    }
    if (touched.isNotEmpty) {
      await _loadIndex();
      revision.value++;
    }
  }

  /// Sends one change. Returns (temporary id, real id) when the website gave something new an id.
  Future<(int?, int?)> _send(Map<String, dynamic> op) async {
    final trip = (op['trip'] as num).toInt();
    final id = (op['id'] as num?)?.toInt();
    switch (op['op']) {
      case 'checklist':
        await holiday.saveChecklist(trip, asMap(op['checklist']));
      case 'visited':
        await holiday.setVisited(trip, op['visited'] == true);
      case 'rename':
        await holiday.rename(trip, asText(op['title']));
      case 'day_title':
        await holiday.editDay(trip, (op['day'] as num).toInt(), asText(op['title']));
      case 'day_info':
        final stay = asMap(op['stay']);
        await holiday.dayInfo(
          trip,
          (op['day'] as num).toInt(),
          setStay: op['setStay'] == true,
          stay: asText(stay['name']).isEmpty ? null : DayStay(asText(stay['name']), address: asText(stay['address']), kind: asText(stay['kind'])),
          // documents still waiting to be sent (temporary ids) are linked once they have real ids
          docs: op['docs'] is List ? [for (final x in op['docs'] as List) if ((x as num) > 0) x.toInt()] : null,
        );
      case 'group_save':
        final g = await bags.saveGroup(tripId: trip, id: id! < 0 ? null : id, name: asText(op['name']));
        if (id < 0) return (id, g.id);
      case 'group_delete':
        await bags.deleteGroup(id!);
      case 'add':
        final rel = op['file'] as String?;
        final bytes = rel == null ? null : await store.readFile(trip, rel);
        if (rel != null && bytes == null) throw ApiException('The file was no longer on this phone.');
        final kind = BagKind.values.byName(asText(op['kind']));
        final (item, _) = await bags.add(
          tripId: trip,
          groupId: (op['group'] as num).toInt(),
          kind: kind,
          name: asText(op['name']),
          url: op['url'] as String?,
          text: op['text'] as String?,
          bytes: bytes,
          fileName: op['fileName'] as String?,
        );
        return (id, item.id);
      case 'update':
        await bags.update(id!, name: op['name'] as String?, groupId: (op['group'] as num?)?.toInt(), url: op['url'] as String?, text: op['text'] as String?);
      case 'delete':
        await bags.delete(id!);
    }
    return (null, null);
  }

  /// Keeps an edit on the phone and queues it for the website.
  Future<Bag> _editBag(int tripId, Future<Map<String, dynamic>> Function(Map<String, dynamic> bag) edit) async {
    final b = await store.readBag(tripId) ?? {'groups': [], 'items': []};
    final op = await edit(b);
    await store.writeBag(tripId, b);
    await _enqueue(op);
    return Bag(await store.readBag(tripId) ?? b);
  }

  Future<void> _enqueue(Map<String, dynamic> op) async {
    final ops = queueChange(await store.readOutbox(), op);
    await store.writeOutbox(ops);
    await _countPending(ops);
    revision.value++;
    unawaited(flush().catchError((_) {}));
  }

  Future<void> _renumberLocal(int tripId, int from, int to) async {
    final b = await store.readBag(tripId);
    if (b == null) return;
    for (final g in asMaps(b['groups'])) {
      if (g['id'] == from) g['id'] = to;
    }
    final items = asMaps(b['items']);
    for (final it in items) {
      if (it['id'] == from) it['id'] = to;
      if (it['groupId'] == from) it['groupId'] = to;
    }
    await store.writeBag(tripId, {...b, 'items': items, 'groups': asMaps(b['groups'])});
    // documents linked to a day by their temporary id
    final t = await store.readTrip(tripId);
    if (t == null) return;
    final plan = asMap(t['plan']);
    final days = asMaps(plan['itinerary']);
    var changed = false;
    for (final d in days) {
      if (d['docs'] is List && (d['docs'] as List).contains(from)) {
        d['docs'] = [for (final x in d['docs'] as List) x == from ? to : x];
        changed = true;
      }
    }
    if (changed) await store.writeTrip(tripId, {...t, 'plan': {...plan, 'itinerary': days}});
  }

  Future<void> _markFailed(int tripId, int itemId, String message) async {
    final b = await store.readBag(tripId);
    if (b == null) return;
    final items = asMaps(b['items']);
    for (final it in items.where((x) => x['id'] == itemId)) {
      it['error'] = message;
    }
    await store.writeBag(tripId, {...b, 'items': items});
  }

  String _describe(Map<String, dynamic> op, String why) {
    final what = switch (op['op']) {
      'add' => '“${asText(op['name']).isEmpty ? asText(op['fileName']).isEmpty ? 'a document' : op['fileName'] : op['name']}” wasn’t added to the Travel Bag',
      'checklist' => 'Your checklist ticks weren’t saved',
      'rename' => 'The trip’s new name “${op['title']}” wasn’t saved',
      'day_title' => 'The new title of day ${op['day']} wasn’t saved',
      'day_info' => 'What you added to day ${op['day']} wasn’t saved',
      'group_save' => 'The group “${op['name']}” wasn’t saved',
      _ => 'A Travel Bag change wasn’t saved',
    };
    return '$what: $why';
  }

  Future<T> _net<T>(Future<T> Function() call) async {
    try {
      final r = await call();
      online.value = true;
      return r;
    } on ApiException catch (e) {
      if (e.offline) online.value = false;
      throw TripException(e.message, offline: e.offline);
    }
  }

  Future<void> _loadIndex() async {
    final t = await store.trips();
    offline.assignAll({
      for (final e in t.entries)
        e.key: OfflineInfo(savedAt: DateTime.fromMillisecondsSinceEpoch(asNum(e.value['savedAt'])?.toInt() ?? 0), bytes: asNum(e.value['bytes'])?.toInt() ?? 0),
    });
  }

  Future<void> _countPending(List<Map<String, dynamic>> ops) async {
    final counts = <int, int>{};
    for (final o in ops) {
      final id = (o['trip'] as num).toInt();
      counts[id] = (counts[id] ?? 0) + 1;
    }
    pending.assignAll(counts);
  }

  /// The last "My trips" list, with every kept trip in it.
  Future<List<TripSummary>> _cachedTrips() async {
    final list = [for (final j in await store.readList()) TripSummary(j)];
    final ids = list.map((t) => t.id).toSet();
    for (final id in offline.keys.where((id) => !ids.contains(id))) {
      final t = await store.readTrip(id);
      final b = await store.readBag(id);
      if (t != null) list.add(Trip(t).toSummary(bagItems: Bag(b ?? {}).items.length));
    }
    return list;
  }

  static int _tempId() => -DateTime.now().microsecondsSinceEpoch;
}

/// Adds [op] to the outbox [ops], folding it into what is already waiting so the website
/// gets as few requests as possible (and never hears of things made and removed offline).
List<Map<String, dynamic>> queueChange(List<Map<String, dynamic>> ops, Map<String, dynamic> op) {
  final out = List<Map<String, dynamic>>.of(ops);
  final kind = op['op'];
  final id = op['id'];
  final temp = id is num && id < 0;
  switch (kind) {
    case 'checklist' || 'visited' || 'rename':
      out.removeWhere((o) => o['op'] == kind && o['trip'] == op['trip']);
    case 'day_title':
      out.removeWhere((o) => o['op'] == kind && o['trip'] == op['trip'] && o['day'] == op['day']);
    case 'group_save' when temp:
      final existing = out.where((o) => o['op'] == 'group_save' && o['id'] == id).firstOrNull;
      if (existing != null) {
        existing['name'] = op['name'];
        return out;
      }
    case 'group_delete' when temp:
      final items = out.where((o) => o['op'] == 'add' && o['group'] == id).map((o) => o['id']).toSet();
      out.removeWhere((o) => (o['op'] == 'group_save' && o['id'] == id) || (o['op'] == 'add' && o['group'] == id) || items.contains(o['id']));
      return out;
    case 'update' when temp:
      final add = out.where((o) => o['op'] == 'add' && o['id'] == id).firstOrNull;
      if (add != null) {
        for (final k in ['name', 'group', 'url', 'text']) {
          if (op.containsKey(k)) add[k] = op[k];
        }
        return out;
      }
    case 'delete' when temp:
      out.removeWhere((o) => o['id'] == id && (o['op'] == 'add' || o['op'] == 'update'));
      return out;
  }
  out.add(op);
  return out;
}

/// The itinerary index of day number [day] (as `holiday_day_index()` on the website), or -1.
int dayIndex(List<Map<String, dynamic>> days, int day) {
  final i = days.indexWhere((d) => asNum(d['day'])?.toInt() == day);
  if (i >= 0) return i;
  return day >= 1 && day <= days.length ? day - 1 : -1;
}

/// Replaces a temporary id with the website's id in a waiting change.
Map<String, dynamic> _renumber(Map<String, dynamic> o, int from, int to) => {
  ...o,
  if (o['id'] == from) 'id': to,
  if (o['group'] == from) 'group': to,
  if (o['docs'] is List) 'docs': [for (final x in o['docs'] as List) x == from ? to : x],
};

/// The name the website gives a document added without one.
String defaultItemName(BagKind kind, {String? url, String? text, String? fileName}) {
  switch (kind) {
    case BagKind.file:
      final base = (fileName ?? '').replaceFirst(RegExp(r'\.[A-Za-z0-9]{2,5}$'), '');
      return base.isEmpty ? 'Document' : base;
    case BagKind.link:
      final host = Uri.tryParse(url ?? '')?.host ?? '';
      return host.isEmpty ? 'Link' : host;
    case BagKind.text:
      final first = (text ?? '').trim().split('\n').first.trim();
      return first.isEmpty ? 'Note' : (first.length > 60 ? first.substring(0, 60) : first);
  }
}

String _ext(String mime, String fileName) {
  const byMime = {
    'application/pdf': '.pdf',
    'image/jpeg': '.jpg',
    'image/png': '.png',
    'image/webp': '.webp',
    'image/gif': '.gif',
    'image/heic': '.heic',
    'image/heif': '.heif',
  };
  if (byMime[mime] != null) return byMime[mime]!;
  final m = RegExp(r'\.[A-Za-z0-9]{2,5}$').firstMatch(fileName);
  return m?[0]?.toLowerCase() ?? '';
}
