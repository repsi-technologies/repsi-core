import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/providers/api_provider.dart';
import '../models/notification_model.dart';

import '../../../l10n/l10n.dart';
class NotificationState {
  final bool isLoading;
  final List<NotificationItem> items;
  final int unreadCount;
  final String? error;
  /// The newest notification that arrived since the last poll, and a counter that changes with each
  /// arrival so listeners can show a pop-up / play a sound exactly once.
  final NotificationItem? latestArrival;
  final int arrivalSeq;

  const NotificationState({
    this.isLoading = false,
    this.items = const [],
    this.unreadCount = 0,
    this.error,
    this.latestArrival,
    this.arrivalSeq = 0,
  });

  NotificationState copyWith({
    bool? isLoading,
    List<NotificationItem>? items,
    int? unreadCount,
    String? error,
    NotificationItem? latestArrival,
    int? arrivalSeq,
  }) {
    return NotificationState(
      isLoading: isLoading ?? this.isLoading,
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      error: error,
      latestArrival: latestArrival ?? this.latestArrival,
      arrivalSeq: arrivalSeq ?? this.arrivalSeq,
    );
  }
}

class NotificationNotifier extends StateNotifier<NotificationState> with WidgetsBindingObserver {
  final ApiClient _api;
  final bool _live;
  Timer? _timer;
  Set<String>? _known;

  /// [live] polls every 30 s and on app resume so the bell badge and pop-ups stay current.
  NotificationNotifier(this._api, {bool live = false})
      : _live = live,
        super(const NotificationState()) {
    if (!live) return;
    fetchNotifications();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => fetchNotifications(silent: true));
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) fetchNotifications(silent: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_live) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> fetchNotifications({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _api.get(ApiEndpoints.notifications);
      final data = response.data;

      List<NotificationItem> notifications = [];
      int unread = 0;

      if (data is Map<String, dynamic>) {
        final items = data['items'] as List<dynamic>? ?? [];
        notifications = items.whereType<Map<String, dynamic>>().map((j) => NotificationItem.fromJson(j)).toList();
        unread = (data['unread_count'] as num?)?.toInt() ?? notifications.where((n) => !n.isRead).length;
      }

      final fresh = _known == null
          ? const <NotificationItem>[]
          : notifications.where((n) => !n.isRead && !_known!.contains(n.id)).toList();
      _known = notifications.map((n) => n.id).toSet();
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        items: notifications,
        unreadCount: unread,
        latestArrival: fresh.isEmpty ? null : fresh.first,
        arrivalSeq: fresh.isEmpty ? null : state.arrivalSeq + 1,
      );
    } catch (_) {
      // Keep whatever was loaded before; never substitute invented notifications.
      if (!mounted || silent) return;
      state = state.copyWith(isLoading: false, error: L10n.current.errorLoadNotifications);
    }
  }

  Future<void> markAsRead(String id) async {
    final updated = state.items.map((item) {
      if (item.id == id) {
        return item.copyWith(isRead: true);
      }
      return item;
    }).toList();

    state = state.copyWith(
      items: updated,
      unreadCount: updated.where((n) => !n.isRead).length,
    );

    try {
      await _api.patch(ApiEndpoints.markNotificationRead(id));
    } catch (_) {
      // Optimistic update retained
    }
  }

  Future<void> markAllAsRead() async {
    final previous = state;
    state = state.copyWith(
      items: state.items.map((n) => n.copyWith(isRead: true)).toList(),
      unreadCount: 0,
    );
    try {
      await _api.post(ApiEndpoints.markAllNotificationsRead);
    } catch (_) {
      state = previous; // The server still has them unread; don't pretend otherwise.
    }
  }
}

final notificationProvider = StateNotifierProvider<NotificationNotifier, NotificationState>((ref) {
  final api = ref.watch(apiClientProvider);
  final signedIn = ref.watch(authProvider.select((s) => s.isAuthenticated));
  ref.watch(authProvider.select((s) => s.activeWorkspaceId)); // switching gym/personal refetches
  return NotificationNotifier(api, live: signedIn);
});
