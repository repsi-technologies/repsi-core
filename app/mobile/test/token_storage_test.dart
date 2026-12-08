import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';

/// Secure storage whose first reads fail, like WebCrypto decrypting in parallel right after sign-in.
class _FlakyStorage extends FlutterSecureStorage {
  _FlakyStorage(this.values, {this.failures = 1});
  final Map<String, String> values;
  int failures;
  int reads = 0;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    reads++;
    if (failures > 0) {
      failures--;
      throw Exception('OperationError: decrypt failed');
    }
    return values[key];
  }

  @override
  Future<bool> containsKey({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      values.containsKey(key);

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value != null) values[key] = value;
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      values.clear();
}

void main() {
  setUp(() async => SecureStorageService(secureStorage: _FlakyStorage({}, failures: 0)).clearAll());

  test('a failed first read is retried instead of sending requests without a token', () async {
    final storage = _FlakyStorage({'repsi_access_token': 'tok'}, failures: 1);
    final service = SecureStorageService(secureStorage: storage);
    // Many screens ask at once after sign-in: one read, everyone gets the token.
    final tokens = await Future.wait([for (var i = 0; i < 5; i++) service.getToken()]);
    expect(tokens, everyElement('tok'));
    expect(storage.reads, 2);
  });

  test('a saved token is available at once to every instance', () async {
    final storage = _FlakyStorage({}, failures: 5);
    await SecureStorageService(secureStorage: storage).saveToken('fresh');
    expect(await SecureStorageService(secureStorage: storage).getToken(), 'fresh');
    expect(storage.reads, 0);
  });

  test('signed out stays signed out without retrying', () async {
    final storage = _FlakyStorage({}, failures: 0);
    expect(await SecureStorageService(secureStorage: storage).getToken(), isNull);
    expect(storage.reads, 1);
  });
}
