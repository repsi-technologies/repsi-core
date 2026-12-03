import 'local_store_io.dart' if (dart.library.js_interop) 'local_store_web.dart' as impl;

/// Small durable text store for the activity module: files on phones/desktop, browser storage
/// on the web. Used for the crash journal of the recording in progress and for the outbox of
/// finished activities waiting to upload.
abstract class LocalTextStore {
  Future<String?> read(String name);
  Future<void> write(String name, String content);
  Future<void> append(String name, String content);
  Future<void> delete(String name);
  Future<List<String>> list(String prefix);

  static Future<LocalTextStore> open(String folder) => impl.openStore(folder);
}

/// In-memory store for tests.
class MemoryTextStore implements LocalTextStore {
  final Map<String, String> files = {};

  @override
  Future<String?> read(String name) async => files[name];

  @override
  Future<void> write(String name, String content) async => files[name] = content;

  @override
  Future<void> append(String name, String content) async => files[name] = (files[name] ?? '') + content;

  @override
  Future<void> delete(String name) async => files.remove(name);

  @override
  Future<List<String>> list(String prefix) async => files.keys.where((k) => k.startsWith(prefix)).toList()..sort();
}
