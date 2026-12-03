import 'package:shared_preferences/shared_preferences.dart';

import 'local_store.dart';

Future<LocalTextStore> openStore(String folder) async =>
    _PrefsStore(await SharedPreferences.getInstance(), 'repsi_$folder/');

class _PrefsStore implements LocalTextStore {
  _PrefsStore(this.prefs, this.ns);
  final SharedPreferences prefs;
  final String ns;

  @override
  Future<String?> read(String name) async => prefs.getString('$ns$name');

  @override
  Future<void> write(String name, String content) => prefs.setString('$ns$name', content);

  @override
  Future<void> append(String name, String content) =>
      prefs.setString('$ns$name', (prefs.getString('$ns$name') ?? '') + content);

  @override
  Future<void> delete(String name) => prefs.remove('$ns$name');

  @override
  Future<List<String>> list(String prefix) async => prefs
      .getKeys()
      .where((k) => k.startsWith('$ns$prefix'))
      .map((k) => k.substring(ns.length))
      .toList()
    ..sort();
}
