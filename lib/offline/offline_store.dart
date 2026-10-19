import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'vault.dart';

/// What is kept on the phone for trips made "available offline".
///
///     <root>/index.json            which trips are kept, when, and for which account
///     <root>/list.json             the last "My trips" list (to show it without internet)
///     <root>/outbox.json           changes made without internet, to send later
///     <root>/trips/<id>/trip.json  the trip and its plan and checklist, as the website sent it
///     <root>/trips/<id>/bag.json   its Travel Bag (items know their downloaded file)
///     <root>/trips/<id>/files/     the Travel Bag's PDFs and photos
///
/// Making a trip online again deletes its folder, which gives the space back to the phone.
///
/// Every file is encrypted with the phone's key ([Vault]); nothing is kept as plain text.
class OfflineStore {
  OfflineStore(this.root, this.vault);

  /// The app's own private folder.
  final Directory root;
  final Vault vault;

  Map<String, dynamic>? _index;

  File get _indexFile => File('${root.path}/index.json');
  File get _listFile => File('${root.path}/list.json');
  File get _outboxFile => File('${root.path}/outbox.json');
  Directory tripDir(int id) => Directory('${root.path}/trips/$id');

  Future<Map<String, dynamic>> _readIndex() async {
    if (_index != null) return _index!;
    final j = await _readJson(_indexFile);
    return _index = j is Map ? j.cast<String, dynamic>() : {'owner': null, 'trips': <String, dynamic>{}};
  }

  Future<void> _saveIndex() => _writeJson(_indexFile, _index);

  /// The account the downloads belong to.
  Future<int?> owner() async => ((await _readIndex())['owner'] as num?)?.toInt();

  Future<void> setOwner(int id) async {
    (await _readIndex())['owner'] = id;
    await _saveIndex();
  }

  /// Trip id → {savedAt (ms), bytes, title}.
  Future<Map<int, Map<String, dynamic>>> trips() async {
    final t = (await _readIndex())['trips'];
    if (t is! Map) return {};
    return {for (final e in t.entries) int.parse('${e.key}'): (e.value as Map).cast<String, dynamic>()};
  }

  Future<void> markSaved(int id, {required String title}) async {
    final idx = await _readIndex();
    final t = (idx['trips'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    t['$id'] = {'savedAt': DateTime.now().millisecondsSinceEpoch, 'bytes': await sizeOf(id), 'title': title};
    idx['trips'] = t;
    await _saveIndex();
  }

  Future<void> _forget(int id) async {
    final idx = await _readIndex();
    (idx['trips'] as Map?)?.remove('$id');
    await _saveIndex();
  }

  Future<Map<String, dynamic>?> readTrip(int id) async => _asMap(await _readJson(File('${tripDir(id).path}/trip.json')));
  Future<void> writeTrip(int id, Map<String, dynamic> json) => _writeJson(File('${tripDir(id).path}/trip.json'), json);
  Future<Map<String, dynamic>?> readBag(int id) async => _asMap(await _readJson(File('${tripDir(id).path}/bag.json')));
  Future<void> writeBag(int id, Map<String, dynamic> json) => _writeJson(File('${tripDir(id).path}/bag.json'), json);

  /// Saves a document's file (encrypted); returns its path relative to the trip folder.
  Future<String> writeFile(int tripId, String name, Uint8List bytes) async {
    final rel = 'files/$name';
    final f = _file(tripId, rel);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(await vault.seal(bytes), flush: true);
    return rel;
  }

  /// A document's file, decrypted; null if it isn't on the phone (or can't be read).
  Future<Uint8List?> readFile(int tripId, String rel) async {
    final f = _file(tripId, rel);
    try {
      if (!await f.exists()) return null;
      return await vault.open(await f.readAsBytes());
    } on VaultException {
      return null;
    }
  }

  Future<bool> hasFile(int tripId, String rel) => _file(tripId, rel).exists();

  File _file(int tripId, String rel) => File('${tripDir(tripId).path}/$rel');

  Future<void> deleteFile(int tripId, String rel) async {
    final f = _file(tripId, rel);
    if (await f.exists()) await f.delete();
  }

  /// Bytes the trip uses on the phone.
  Future<int> sizeOf(int id) async {
    final dir = tripDir(id);
    if (!await dir.exists()) return 0;
    var n = 0;
    await for (final e in dir.list(recursive: true)) {
      if (e is File) n += await e.length();
    }
    return n;
  }

  /// Removes everything kept for the trip.
  Future<void> deleteTrip(int id) async {
    final dir = tripDir(id);
    if (await dir.exists()) await dir.delete(recursive: true);
    await _forget(id);
  }

  Future<List<Map<String, dynamic>>> readList() async {
    final j = await _readJson(_listFile);
    return j is List ? [for (final x in j.whereType<Map>()) x.cast<String, dynamic>()] : [];
  }

  Future<void> writeList(List<Map<String, dynamic>> trips) => _writeJson(_listFile, trips);

  Future<List<Map<String, dynamic>>> readOutbox() async {
    final j = await _readJson(_outboxFile);
    return j is List ? [for (final x in j.whereType<Map>()) x.cast<String, dynamic>()] : [];
  }

  Future<void> writeOutbox(List<Map<String, dynamic>> ops) => _writeJson(_outboxFile, ops);

  /// Removes everything (signing out, or another account signing in).
  Future<void> wipe() async {
    _index = null;
    if (await root.exists()) await root.delete(recursive: true);
  }

  static Map<String, dynamic>? _asMap(Object? j) => j is Map ? j.cast<String, dynamic>() : null;

  Future<Object?> _readJson(File f) async {
    try {
      if (!await f.exists()) return null;
      return jsonDecode(utf8.decode(await vault.open(await f.readAsBytes())));
    } catch (_) {
      return null;
    }
  }

  // Written to a temporary file first, so a crash never leaves half a file.
  Future<void> _writeJson(File f, Object? value) async {
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(await vault.seal(utf8.encode(jsonEncode(value))), flush: true);
    await tmp.rename(f.path);
  }
}
