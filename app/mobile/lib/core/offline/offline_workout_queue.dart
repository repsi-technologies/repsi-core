import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class QueuedWorkoutItem {
  final String clientRef;
  final Map<String, dynamic> payload;
  final String queuedAt;
  final int retryCount;
  final String? lastError;

  const QueuedWorkoutItem({
    required this.clientRef,
    required this.payload,
    required this.queuedAt,
    this.retryCount = 0,
    this.lastError,
  });

  factory QueuedWorkoutItem.fromJson(Map<String, dynamic> json) {
    return QueuedWorkoutItem(
      clientRef: json['client_ref']?.toString() ?? '',
      payload: Map<String, dynamic>.from(json['payload'] as Map? ?? const {}),
      queuedAt: json['queued_at']?.toString() ?? DateTime.now().toUtc().toIso8601String(),
      retryCount: (json['retry_count'] as num?)?.toInt() ?? 0,
      lastError: json['last_error']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'client_ref': clientRef,
        'payload': payload,
        'queued_at': queuedAt,
        'retry_count': retryCount,
        if (lastError != null) 'last_error': lastError,
      };

  QueuedWorkoutItem copyWith({int? retryCount, String? lastError}) => QueuedWorkoutItem(
        clientRef: clientRef,
        payload: payload,
        queuedAt: queuedAt,
        retryCount: retryCount ?? this.retryCount,
        lastError: lastError ?? this.lastError,
      );
}

/// SharedPreferences-backed offline workout/activity queue keyed by stable `client_ref` IDs.
class OfflineWorkoutQueue {
  static const String _queueKey = 'repsi_offline_workout_queue_v1';
  static const String _cachedPlansKey = 'repsi_cached_personal_plans_v1';

  final SharedPreferences _prefs;

  OfflineWorkoutQueue(this._prefs);

  static Future<OfflineWorkoutQueue> open() async {
    final prefs = await SharedPreferences.getInstance();
    return OfflineWorkoutQueue(prefs);
  }

  List<QueuedWorkoutItem> listPending() {
    final raw = _prefs.getString(_queueKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => QueuedWorkoutItem.fromJson(Map<String, dynamic>.from(e)))
          .where((item) => item.clientRef.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  int get pendingCount => listPending().length;

  Future<void> enqueue(Map<String, dynamic> activityPayload) async {
    final items = List<QueuedWorkoutItem>.from(listPending());
    final ref = (activityPayload['client_ref']?.toString().isNotEmpty == true)
        ? activityPayload['client_ref'].toString()
        : 'offline-${DateTime.now().microsecondsSinceEpoch}';
    final normalizedPayload = {
      ...activityPayload,
      'client_ref': ref,
    };
    final existingIdx = items.indexWhere((i) => i.clientRef == ref);
    final nextItem = QueuedWorkoutItem(
      clientRef: ref,
      payload: normalizedPayload,
      queuedAt: DateTime.now().toUtc().toIso8601String(),
    );
    if (existingIdx >= 0) {
      items[existingIdx] = nextItem;
    } else {
      items.add(nextItem);
    }
    await _saveList(items);
  }

  Future<void> removeSynced(Iterable<String> clientRefs) async {
    final refs = clientRefs.toSet();
    if (refs.isEmpty) return;
    final remaining = listPending().where((i) => !refs.contains(i.clientRef)).toList();
    await _saveList(remaining);
  }

  Future<void> markFailed(Iterable<String> clientRefs, String error) async {
    final refs = clientRefs.toSet();
    if (refs.isEmpty) return;
    final updated = listPending()
        .map((item) => refs.contains(item.clientRef)
            ? item.copyWith(retryCount: item.retryCount + 1, lastError: error)
            : item)
        .toList();
    await _saveList(updated);
  }

  Future<void> clearAll() => _prefs.remove(_queueKey);

  Future<void> cachePlans(List<Map<String, dynamic>> plans) async {
    await _prefs.setString(_cachedPlansKey, jsonEncode(plans));
  }

  List<Map<String, dynamic>> getCachedPlans() {
    final raw = _prefs.getString(_cachedPlansKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveList(List<QueuedWorkoutItem> items) async {
    await _prefs.setString(_queueKey, jsonEncode(items.map((e) => e.toJson()).toList()));
  }
}
