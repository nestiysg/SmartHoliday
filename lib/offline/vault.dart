import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypts everything Smart Holiday keeps on the phone for offline trips (plans, checklists,
/// Travel Bag documents, the outbox) with AES-256-GCM.
///
/// The key is made on the phone the first time and kept in the iPhone Keychain / Android
/// Keystore-backed storage, never in a file and never sent anywhere. It is "this device only":
/// a phone backup holds the encrypted files but not the key, so they can't be read elsewhere
/// (offline trips can always be downloaded again from nestiy.com).
class Vault {
  Vault(this._key);

  final SecretKey _key;
  static final _aes = AesGcm.with256bits();

  /// Marks a sealed file and its format version.
  static final _magic = ascii.encode('NSH1');

  static const _storageKey = 'nestiy_holiday_offline_key';
  static const _options = IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device);

  /// The phone's key, made the first time. [fresh] tells the caller a new key was made, so
  /// anything kept under an old (lost) key can't be read and should be removed.
  static Future<(Vault, bool fresh)> fromKeychain({FlutterSecureStorage storage = const FlutterSecureStorage()}) async {
    // On Android the read can fail (e.g. after a reinstall, or when Google's backup restored the
    // app's storage without its Keystore key): then the old key is gone, so start with a new one.
    String? saved;
    try {
      saved = await storage.read(key: _storageKey, iOptions: _options).timeout(const Duration(seconds: 5));
    } catch (_) {
      saved = null;
      try {
        await storage.deleteAll(iOptions: _options);
      } catch (_) {}
    }
    if (saved != null) {
      try {
        final bytes = base64Decode(saved);
        if (bytes.length == 32) return (Vault(SecretKey(bytes)), false);
      } on FormatException {
        // fall through: make a new key
      }
    }
    final key = await _aes.newSecretKey();
    try {
      await storage.write(key: _storageKey, value: base64Encode(await key.extractBytes()), iOptions: _options).timeout(const Duration(seconds: 5));
    } catch (_) {
      // can't keep the key: offline trips work for this run and are made again next time
    }
    return (Vault(key), true);
  }

  /// A vault with a new random key (tests).
  static Future<Vault> random() async => Vault(await _aes.newSecretKey());

  Future<Uint8List> seal(List<int> plain) async {
    final box = await _aes.encrypt(plain, secretKey: _key);
    return Uint8List.fromList([..._magic, ...box.concatenation()]);
  }

  /// Throws [VaultException] if the data isn't sealed with this key or was changed.
  Future<Uint8List> open(List<int> sealed) async {
    if (sealed.length < _magic.length + 28 || !_startsWithMagic(sealed)) throw const VaultException();
    try {
      final box = SecretBox.fromConcatenation(sealed.sublist(_magic.length), nonceLength: _aes.nonceLength, macLength: _aes.macAlgorithm.macLength);
      return Uint8List.fromList(await _aes.decrypt(box, secretKey: _key));
    } on SecretBoxAuthenticationError {
      throw const VaultException();
    }
  }

  static bool _startsWithMagic(List<int> data) {
    for (var i = 0; i < _magic.length; i++) {
      if (data[i] != _magic[i]) return false;
    }
    return true;
  }
}

class VaultException implements Exception {
  const VaultException();
  @override
  String toString() => 'This saved file can’t be read on this phone.';
}
