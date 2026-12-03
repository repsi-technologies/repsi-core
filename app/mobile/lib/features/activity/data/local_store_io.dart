import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'local_store.dart';

Future<LocalTextStore> openStore(String folder) async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}${Platform.pathSeparator}$folder');
  await dir.create(recursive: true);
  return _FileStore(dir);
}

class _FileStore implements LocalTextStore {
  _FileStore(this.dir);
  final Directory dir;

  File _f(String name) => File('${dir.path}${Platform.pathSeparator}$name');

  @override
  Future<String?> read(String name) async {
    final f = _f(name);
    return await f.exists() ? f.readAsString() : null;
  }

  /// Write-then-rename, so a crash mid-write never leaves a half file behind.
  @override
  Future<void> write(String name, String content) async {
    final tmp = _f('$name.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(_f(name).path);
  }

  @override
  Future<void> append(String name, String content) =>
      _f(name).writeAsString(content, mode: FileMode.append, flush: true);

  @override
  Future<void> delete(String name) async {
    final f = _f(name);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<List<String>> list(String prefix) async {
    if (!await dir.exists()) return const [];
    final names = <String>[];
    await for (final e in dir.list()) {
      final name = e.uri.pathSegments.last;
      if (e is File && name.startsWith(prefix) && !name.endsWith('.tmp')) names.add(name);
    }
    return names..sort();
  }
}
