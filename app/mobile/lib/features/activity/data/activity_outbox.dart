import 'dart:convert';

import 'package:dio/dio.dart';

import 'local_store.dart';

/// Result of trying to upload one finished activity.
enum UploadResult { uploaded, offline, rejected }

typedef ActivityUploader = Future<Map<String, dynamic>> Function(Map<String, dynamic> payload);

class OutboxItem {
  final String clientRef;
  final Map<String, dynamic> payload;
  final String? error; // set when the server rejected it (kept, never silently dropped)

  const OutboxItem(this.clientRef, this.payload, this.error);
}

/// Finished activities waiting for the server, one file each.
///
/// An activity is written here *before* the first upload attempt and deleted only after the
/// server confirms it, so a crash, a dead network or a 500 never loses a run. Uploads are one
/// request per activity (GPS payloads are too big for the batch sync endpoint), and the server's
/// `client_ref` check makes retries safe.
class ActivityOutbox {
  ActivityOutbox(this._store, this._upload);

  final LocalTextStore _store;
  final ActivityUploader _upload;
  bool _flushing = false;

  static String _name(String ref) => 'out_$ref.json';
  static String _failed(String ref) => 'failed_$ref.json';
  static String _tries(String ref) => 'tries_$ref.txt';

  Future<int> _bumpTries(String ref) async {
    final n = (int.tryParse(await _store.read(_tries(ref)) ?? '') ?? 0) + 1;
    await _store.write(_tries(ref), '$n');
    return n;
  }

  /// JSON can't carry NaN/Infinity (e.g. pace of a run with no movement): drop those values.
  static Object? _clean(Object? v) {
    if (v is double && !v.isFinite) return null;
    if (v is Map) {
      return <String, dynamic>{
        for (final e in v.entries)
          if (!(e.value is double && !(e.value as double).isFinite)) e.key.toString(): _clean(e.value),
      };
    }
    if (v is List) return [for (final x in v) _clean(x)];
    return v;
  }

  /// Moves a failed activity back to the upload queue (after a fix or a server outage).
  Future<void> retryFailed(String clientRef) async {
    final raw = await _store.read(_failed(clientRef));
    if (raw == null) return;
    final payload = (jsonDecode(raw) as Map)['payload'];
    await _store.write(_name(clientRef), jsonEncode(_clean(payload)));
    await _store.delete(_failed(clientRef));
  }

  Future<void> add(Map<String, dynamic> payload) async {
    final ref = payload['client_ref'] as String;
    await _store.write(_name(ref), jsonEncode(_clean(payload)));
  }

  Future<List<OutboxItem>> pending() async => _read('out_');
  Future<List<OutboxItem>> failed() async => _read('failed_');

  Future<List<OutboxItem>> _read(String prefix) async {
    final out = <OutboxItem>[];
    for (final name in await _store.list(prefix)) {
      final raw = await _store.read(name);
      if (raw == null) continue;
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        final payload = Map<String, dynamic>.from((j['payload'] ?? j) as Map);
        out.add(OutboxItem(payload['client_ref'] as String, payload, j['error'] as String?));
      } catch (_) {
        // unreadable file: leave it for inspection rather than deleting data
      }
    }
    return out;
  }

  /// Uploads one activity now. The returned map is the server's activity when uploaded.
  Future<(UploadResult, Map<String, dynamic>?)> send(String clientRef) async {
    final raw = await _store.read(_name(clientRef));
    if (raw == null) return (UploadResult.uploaded, null);
    final payload = _clean(jsonDecode(raw)) as Map<String, dynamic>;
    try {
      final saved = await _upload(payload);
      await _store.delete(_name(clientRef));
      await _store.delete(_tries(clientRef));
      return (UploadResult.uploaded, saved);
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      // Reached the server but it failed (5xx) or the request never left (encoding error):
      // after a few attempts show it as "not uploaded" with the reason instead of waiting forever.
      final reachedOrBroken = (code != null && code >= 500) ||
          (e.response == null && e.type == DioExceptionType.unknown && e.error is! Exception);
      if (reachedOrBroken && await _bumpTries(clientRef) >= 4) {
        await _store.write(_failed(clientRef),
            jsonEncode({'payload': payload, 'error': code != null ? 'Server error ($code). Try again later.' : '${e.error}'}));
        await _store.delete(_name(clientRef));
        await _store.delete(_tries(clientRef));
        return (UploadResult.rejected, null);
      }
      final permanent = code != null && code >= 400 && code < 500 && code != 408 && code != 429 && code != 401;
      if (!permanent) return (UploadResult.offline, null);
      // Validation error: keep the data and say why, so it can be fixed or reported.
      final detail = e.response?.data is Map ? (e.response!.data as Map)['detail']?.toString() : null;
      await _store.write(_failed(clientRef), jsonEncode({'payload': payload, 'error': detail ?? 'HTTP $code'}));
      await _store.delete(_name(clientRef));
      return (UploadResult.rejected, null);
    } catch (_) {
      return (UploadResult.offline, null);
    }
  }

  /// Retries everything pending (app start, connectivity back, pull-to-refresh).
  Future<int> flush() async {
    if (_flushing) return 0;
    _flushing = true;
    var uploaded = 0;
    try {
      for (final item in await pending()) {
        final (result, _) = await send(item.clientRef);
        if (result == UploadResult.uploaded) uploaded++;
        if (result == UploadResult.offline) break; // no point hammering a dead network
      }
    } finally {
      _flushing = false;
    }
    return uploaded;
  }

  Future<void> discardFailed(String clientRef) => _store.delete(_failed(clientRef));
}
