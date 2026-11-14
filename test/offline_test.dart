import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_holiday/checklist/checklist_builder.dart';
import 'package:smart_holiday/offline/offline_store.dart';
import 'package:smart_holiday/offline/trip_repository.dart';
import 'package:smart_holiday/offline/vault.dart';
import 'package:smart_holiday/trips/models.dart';

import 'support/fake_server.dart';

void main() {
  late Directory tmp;
  late FakeSite site;
  late TripRepository repo;
  late int tokyo;
  late int mei;
  late int ticket;
  late Vault vault;

  TripRepository newRepo() => TripRepository(holiday: FakeHolidayApi(site), bags: FakeBagApi(site), store: OfflineStore(Directory('${tmp.path}/offline'), vault), tempDir: () async => tmp);

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('holiday-test');
    vault = await Vault.random();
    site = FakeSite();
    tokyo = site.addTrip('7 days in Tokyo & Kyoto');
    site.addTrip('Bali escape');
    mei = site.addGroup(tokyo, 'Mei');
    ticket = site.addFile(tokyo, mei, 'Flight e-ticket', List.filled(300, 7));
    repo = newRepo();
    await repo.init();
    await repo.ensureOwner(1);
    await repo.loadTrips();
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('a trip is online by default and needs internet', () async {
    expect(repo.isOffline(tokyo), isFalse);
    site.down = true;
    await expectLater(repo.trip(tokyo), throwsA(isA<TripException>().having((e) => e.offline, 'offline', true)));
    expect(repo.online.value, isFalse);
  });

  test('making a trip offline downloads the plan, checklist, Travel Bag and its files', () async {
    await repo.makeOffline(tokyo);
    expect(repo.isOffline(tokyo), isTrue);
    expect(repo.offline[tokyo]!.bytes, greaterThan(300));

    site.down = true; // no internet from here on
    final t = await repo.trip(tokyo);
    expect(t.title, '7 days in Tokyo & Kyoto');
    final b = await repo.bag(tokyo);
    expect(b.groups.single.name, 'Mei');
    final item = b.items.single;
    final f = await repo.file(tokyo, item);
    expect(await f.readAsBytes(), List.filled(300, 7));
  });

  test('the kept trips and the list survive an app restart without internet', () async {
    await repo.makeOffline(tokyo);
    site.down = true;
    final again = newRepo();
    await again.init();
    expect(again.isOffline(tokyo), isTrue);
    expect(again.trips.map((t) => t.id), containsAll([tokyo]));
    expect((await again.trip(tokyo)).title, '7 days in Tokyo & Kyoto');
  });

  test('offline changes are kept on the phone and sent when back online', () async {
    await repo.makeOffline(tokyo);
    site.down = true;

    await repo.saveChecklist(tokyo, ChecklistState(done: {'documents:passport': true}));
    var b = await repo.saveGroup(tokyo, name: 'Daniel');
    final daniel = b.groups.firstWhere((g) => g.name == 'Daniel').id;
    expect(daniel, isNegative); // a temporary id until the website gives one
    b = await repo.addItem(tokyo, daniel, BagKind.text, text: 'Hotel ref ABC123');
    b = await repo.addItem(tokyo, daniel, BagKind.file, bytes: Uint8List.fromList(List.filled(50, 1)), fileName: 'passport.pdf', mime: 'application/pdf');
    b = await repo.updateItem(tokyo, ticket, name: 'Outbound ticket');
    expect(repo.pendingFor(tokyo), 5);

    // Everything works on the phone meanwhile.
    expect((await repo.trip(tokyo)).checklist, {'done': {'documents:passport': true}, 'custom': [], 'removed': []});
    b = await repo.bag(tokyo);
    expect(b.itemsIn(daniel).map((i) => i.name), containsAll(['Hotel ref ABC123', 'passport']));
    expect(b.items.firstWhere((i) => i.id == ticket).name, 'Outbound ticket');
    expect(site.groups.values.where((g) => g['name'] == 'Daniel'), isEmpty);

    // Back online: everything reaches the website, in order, with the website's ids.
    site.down = false;
    await repo.connectionChanged(true);
    expect(repo.pendingFor(tokyo), 0);
    expect(site.trips[tokyo]!['checklist'], {'done': {'documents:passport': true}, 'custom': [], 'removed': []});
    final realDaniel = site.groups.values.firstWhere((g) => g['name'] == 'Daniel')['id'] as int;
    expect(site.items.values.where((i) => i['groupId'] == realDaniel).map((i) => i['name']), containsAll(['Hotel ref ABC123', 'passport']));
    expect(site.items[ticket]!['name'], 'Outbound ticket');
    expect(repo.sentIds.values, contains(realDaniel));

    // The phone's copy now uses the website's ids too.
    b = await repo.bag(tokyo);
    expect(b.groups.map((g) => g.id), contains(realDaniel));
    expect(b.items.where((i) => i.pending), isEmpty);
  });

  test('things made and removed offline never reach the website', () async {
    await repo.makeOffline(tokyo);
    site.down = true;
    var b = await repo.saveGroup(tokyo, name: 'Temp');
    final g = b.groups.firstWhere((x) => x.name == 'Temp').id;
    b = await repo.addItem(tokyo, g, BagKind.link, url: 'https://example.com');
    await repo.saveGroup(tokyo, id: g, name: 'Renamed');
    await repo.deleteGroup(tokyo, g);
    expect(repo.pendingFor(tokyo), 0);
    site.down = false;
    final before = site.calls;
    await repo.flush();
    expect(site.calls, before);
  });

  test('a change the website refuses is reported and the document stays visible', () async {
    await repo.makeOffline(tokyo);
    site.down = true;
    await repo.addItem(tokyo, mei, BagKind.file, bytes: Uint8List.fromList(List.filled(800, 1)), fileName: 'big.pdf', mime: 'application/pdf');
    site.down = false;
    await repo.flush();
    expect(repo.pendingFor(tokyo), 0);
    expect(repo.problems.single, contains('big.pdf'));
    final failed = (await repo.bag(tokyo)).items.firstWhere((i) => i.pending);
    expect(failed.json['error'], contains('storage'));
  });

  test('a file over the largest size is refused straight away offline', () async {
    await repo.makeOffline(tokyo);
    site.down = true;
    await expectLater(
      repo.addItem(tokyo, mei, BagKind.file, bytes: Uint8List(1001), fileName: 'huge.pdf', mime: 'application/pdf'),
      throwsA(isA<TripException>()),
    );
    expect(repo.pendingFor(tokyo), 0);
  });

  test('making a trip online sends what is waiting, then frees the phone space', () async {
    await repo.makeOffline(tokyo);
    final dir = Directory('${tmp.path}/offline/trips/$tokyo');
    expect(await dir.exists(), isTrue);
    site.down = true;
    await repo.setVisited(tokyo, true);

    // Without internet the waiting change would be lost, so the copy stays.
    await expectLater(repo.makeOnline(tokyo), throwsA(isA<TripException>().having((e) => e.offline, 'offline', true)));
    expect(repo.isOffline(tokyo), isTrue);

    site.down = false;
    await repo.makeOnline(tokyo);
    expect(site.trips[tokyo]!['visited'], isTrue);
    expect(repo.isOffline(tokyo), isFalse);
    expect(await dir.exists(), isFalse);
    expect(repo.offlineBytes, 0);
  });

  test('a kept trip picks up changes made on the website', () async {
    await repo.makeOffline(tokyo);
    site.trips[tokyo]!['title'] = 'Tokyo, Kyoto & Osaka';
    final added = site.addFile(tokyo, mei, 'Hotel booking', List.filled(120, 3));
    site.items.remove(ticket);
    site.files.remove(ticket);
    await repo.refreshOfflineTrip(tokyo);

    site.down = true;
    expect((await repo.trip(tokyo)).title, 'Tokyo, Kyoto & Osaka');
    final b = await repo.bag(tokyo);
    expect(b.items.map((i) => i.id), [added]);
    expect(await (await repo.file(tokyo, b.items.single)).readAsBytes(), List.filled(120, 3));
    expect(await File('${tmp.path}/offline/trips/$tokyo/files/$ticket.pdf').exists(), isFalse);
  });

  group('editing the plan', () {
    late int kyoto;
    setUp(() async {
      kyoto = site.addTrip('Kyoto', plan: {
        'title': 'Kyoto',
        'trip': {'days': 2},
        'itinerary': [
          {'day': 1, 'title': 'Temples', 'morning': 'Kiyomizu-dera'},
          {'day': 2, 'title': 'Arashiyama', 'morning': 'Bamboo grove'},
        ],
      });
      await repo.loadTrips();
    });

    test('online: rename and change a day, then Update trip rewrites it', () async {
      var t = await repo.renameTrip(kyoto, 'Autumn in Kyoto');
      expect(t.title, 'Autumn in Kyoto');
      expect(site.trips[kyoto]!['title'], 'Autumn in Kyoto');
      expect(repo.trips.firstWhere((x) => x.id == kyoto).title, 'Autumn in Kyoto');

      t = await repo.editDayTitle(kyoto, 2, 'Nara deer park');
      expect(t.plan.itinerary[1]['edited'], isTrue);
      t = await repo.updateDay(kyoto, 2);
      expect(t.plan.itinerary[1]['title'], 'Nara deer park');
      expect(t.plan.itinerary[1]['morning'], contains('Nara deer park'));
      expect(t.plan.itinerary[1]['edited'], isNull);
    });

    test('offline: edits wait in the outbox; Update trip needs internet', () async {
      await repo.makeOffline(kyoto);
      site.down = true;
      await repo.renameTrip(kyoto, 'Kyoto again');
      await repo.renameTrip(kyoto, 'Autumn in Kyoto');
      var t = await repo.editDayTitle(kyoto, 1, 'Fushimi Inari');
      expect(t.plan.itinerary.first['edited'], isTrue);
      expect((await repo.trip(kyoto)).title, 'Autumn in Kyoto');
      expect(repo.pendingFor(kyoto), 2); // the two renames are one change
      await expectLater(repo.updateDay(kyoto, 1), throwsA(isA<TripException>().having((e) => e.offline, 'offline', true)));

      site.down = false;
      t = await repo.updateDay(kyoto, 1); // sends the waiting edits first
      expect(repo.pendingFor(kyoto), 0);
      expect(site.trips[kyoto]!['title'], 'Autumn in Kyoto');
      expect(t.plan.itinerary.first['morning'], contains('Fushimi Inari'));
      expect((await repo.trip(kyoto)).plan.itinerary.first['morning'], contains('Fushimi Inari')); // kept on the phone
    });
  });

  group('a day’s stay and documents', () {
    setUp(() async {
      (site.trips[tokyo]!['plan'] as Map)['itinerary'] = [
        {'day': 1, 'city': 'Tokyo', 'title': 'Arrive'},
        {'day': 2, 'city': 'Tokyo', 'title': 'Old and new Tokyo'},
      ];
      await repo.loadTrips();
    });

    test('online: saved on the website; unknown documents are dropped', () async {
      var t = await repo.setDayInfo(tokyo, 1, setStay: true, stay: const DayStay('Hotel Gracery Shinjuku', address: 'Kabukicho, Tokyo'));
      expect(DayStay.of(t.plan.itinerary.first)?.name, 'Hotel Gracery Shinjuku');
      t = await repo.setDayInfo(tokyo, 1, docs: [ticket, 999999]);
      expect(dayDocs(t.plan.itinerary.first), [ticket]);
      expect(DayStay.of(t.plan.itinerary.first)?.name, 'Hotel Gracery Shinjuku', reason: 'changing the documents keeps the stay');
      t = await repo.setDayInfo(tokyo, 1, setStay: true);
      expect(DayStay.of(t.plan.itinerary.first), isNull);
    });

    test('offline: a document added without internet is linked once it has its real id', () async {
      await repo.makeOffline(tokyo);
      site.down = true;
      await repo.setDayInfo(tokyo, 1, setStay: true, stay: const DayStay('Home', address: '12 Orchard Road', kind: 'home'));
      final b = await repo.addItem(tokyo, mei, BagKind.link, url: 'https://example.com/jr-pass', name: 'JR Pass');
      final temp = b.items.firstWhere((i) => i.name == 'JR Pass').id;
      expect(temp, isNegative);
      var t = await repo.setDayInfo(tokyo, 1, docs: [ticket, temp]);
      expect(dayDocs(t.plan.itinerary.first), [ticket, temp]);
      expect(repo.pendingFor(tokyo), 3);

      site.down = false;
      await repo.flush();
      expect(repo.pendingFor(tokyo), 0);
      final real = site.items.entries.firstWhere((e) => e.value['name'] == 'JR Pass').key;
      final day = ((site.trips[tokyo]!['plan'] as Map)['itinerary'] as List).first as Map;
      expect(day['docs'], [ticket, real]);
      expect((day['stay'] as Map)['kind'], 'home');
      t = await repo.trip(tokyo);
      expect(dayDocs(t.plan.itinerary.first), [ticket, real], reason: 'the phone copy has the real id too');
    });
  });

  test('a failed download leaves nothing behind', () async {
    site.files.remove(ticket); // the website lost the file: the download fails
    await expectLater(repo.makeOffline(tokyo), throwsA(anything));
    expect(repo.isOffline(tokyo), isFalse);
    expect(await Directory('${tmp.path}/offline/trips/$tokyo').exists(), isFalse);
  });

  test('another account signing in removes the downloads', () async {
    await repo.makeOffline(tokyo);
    await repo.ensureOwner(2);
    expect(repo.isOffline(tokyo), isFalse);
    expect(await Directory('${tmp.path}/offline/trips/$tokyo').exists(), isFalse);
  });

  test('a trip deleted on the website goes from the phone too', () async {
    await repo.makeOffline(tokyo);
    site.trips.remove(tokyo);
    await repo.loadTrips();
    expect(repo.isOffline(tokyo), isFalse);
  });

  test('everything kept on the phone is encrypted', () async {
    site.trips[tokyo]!['checklist'] = {'done': {'documents:passport-secret-tick': true}, 'custom': []};
    site.addFile(tokyo, mei, 'Passport scan', 'PASSPORT E1234567'.codeUnits);
    await repo.makeOffline(tokyo);
    site.down = true;
    await repo.addItem(tokyo, mei, BagKind.text, text: 'Hotel booking ref HOTELREF99');
    var files = 0;
    for (final f in Directory('${tmp.path}/offline').listSync(recursive: true).whereType<File>()) {
      files++;
      final raw = String.fromCharCodes(f.readAsBytesSync());
      for (final secret in ['Tokyo', 'passport-secret-tick', 'E1234567', 'HOTELREF99', 'Mei']) {
        expect(raw.contains(secret), isFalse, reason: '${f.path} holds "$secret" as plain text');
      }
      expect(raw.startsWith('NSH1'), isTrue, reason: f.path);
    }
    expect(files, greaterThanOrEqualTo(6)); // index, list, outbox, trip, bag, files
    // ...but it all reads back on this phone.
    final passport = (await repo.bag(tokyo)).items.firstWhere((i) => i.name == 'Passport scan');
    expect(String.fromCharCodes(await repo.bytes(tokyo, passport)), 'PASSPORT E1234567');
  });

  test('without the key the phone copy can\'t be read', () async {
    await repo.makeOffline(tokyo);
    final other = OfflineStore(Directory('${tmp.path}/offline'), await Vault.random());
    expect(await other.readTrip(tokyo), isNull);
    expect(await other.trips(), isEmpty);
    final item = (await repo.bag(tokyo)).items.single;
    expect(await other.readFile(tokyo, item.localFile!), isNull);
    final sealed = await vault.seal([1, 2, 3]);
    sealed[sealed.length - 1] ^= 1; // a changed byte is noticed
    await expectLater(vault.open(sealed), throwsA(isA<VaultException>()));
  });

  test('documents opened in another app are short-lived copies', () async {
    await repo.makeOffline(tokyo);
    final item = (await repo.bag(tokyo)).items.single;
    final f = await repo.file(tokyo, item);
    expect(await f.readAsBytes(), List.filled(300, 7));
    await repo.clearOpenedFiles();
    expect(await f.exists(), isFalse);
  });

  group('queueChange', () {
    test('keeps only the latest checklist of a trip', () {
      var ops = queueChange([], {'op': 'checklist', 'trip': 1, 'checklist': {'a': 1}});
      ops = queueChange(ops, {'op': 'checklist', 'trip': 2, 'checklist': {}});
      ops = queueChange(ops, {'op': 'checklist', 'trip': 1, 'checklist': {'b': 2}});
      expect(ops.map((o) => [o['trip'], o['checklist']]), [
        [2, {}],
        [1, {'b': 2}],
      ]);
    });

    test('folds edits of something made offline into its creation', () {
      var ops = queueChange([], {'op': 'add', 'trip': 1, 'id': -5, 'group': 3, 'kind': 'text', 'name': '', 'text': 'a'});
      ops = queueChange(ops, {'op': 'update', 'trip': 1, 'id': -5, 'name': 'Refs', 'text': 'b'});
      expect(ops.single['name'], 'Refs');
      expect(ops.single['text'], 'b');
      ops = queueChange(ops, {'op': 'delete', 'trip': 1, 'id': -5});
      expect(ops, isEmpty);
    });

    test('keeps edits of things that are already on the website', () {
      var ops = queueChange([], {'op': 'update', 'trip': 1, 'id': 9, 'name': 'x'});
      ops = queueChange(ops, {'op': 'delete', 'trip': 1, 'id': 9});
      expect(ops.map((o) => o['op']), ['update', 'delete']);
    });
  });

  test('default names match the website', () {
    expect(defaultItemName(BagKind.file, fileName: 'Return ticket.pdf'), 'Return ticket');
    expect(defaultItemName(BagKind.link, url: 'https://www.japanrailpass.net/en/'), 'www.japanrailpass.net');
    expect(defaultItemName(BagKind.text, text: '\nHotel: ABC\nFlight: XYZ'), 'Hotel: ABC');
  });

  test('sizes read like the website', () {
    expect(formatBytes(820 * 1024), '820 KB');
    expect(formatBytes((3.4 * 1024 * 1024).round()), '3.4 MB');
    expect(formatBytes(12 * 1024 * 1024), '12 MB');
  });
}
