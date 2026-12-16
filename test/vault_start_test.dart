// The app must start even when the phone's secure storage fails (Android Keystore after a
// reinstall or a restored backup): the vault makes a new key instead of throwing.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_holiday/offline/vault.dart';

class _BrokenStorage extends FlutterSecureStorage {
  const _BrokenStorage({this.writeFails = false});
  final bool writeFails;

  @override
  Future<String?> read({required String key, AppleOptions? iOptions, AndroidOptions? aOptions, LinuxOptions? lOptions, WebOptions? webOptions, AppleOptions? mOptions, WindowsOptions? wOptions}) async =>
      throw Exception('BadPaddingException: the Keystore key is gone');

  @override
  Future<void> write({required String key, required String? value, AppleOptions? iOptions, AndroidOptions? aOptions, LinuxOptions? lOptions, WebOptions? webOptions, AppleOptions? mOptions, WindowsOptions? wOptions}) async {
    if (writeFails) throw Exception('Keystore unavailable');
  }

  @override
  Future<void> deleteAll({AppleOptions? iOptions, AndroidOptions? aOptions, LinuxOptions? lOptions, WebOptions? webOptions, AppleOptions? mOptions, WindowsOptions? wOptions}) async {}
}

void main() {
  test('a failing read gives a new key, not an error', () async {
    final (vault, fresh) = await Vault.fromKeychain(storage: const _BrokenStorage());
    expect(fresh, isTrue);
    final sealed = await vault.seal([1, 2, 3]);
    expect(await vault.open(sealed), [1, 2, 3]);
  });

  test('even when the key can’t be saved, the app still starts', () async {
    final (_, fresh) = await Vault.fromKeychain(storage: const _BrokenStorage(writeFails: true));
    expect(fresh, isTrue);
  });
}
