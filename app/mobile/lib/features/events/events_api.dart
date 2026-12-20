import '../../core/providers/smooth_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/config/app_config.dart';
import '../../core/api/api_time.dart';
import '../../core/providers/api_provider.dart';

/// A gym event (`/events`): an open day, challenge or workshop members can say they're coming to.
class GymEvent {
  final String id, title, status;
  final String? description, location;
  final DateTime startsAt;
  final DateTime? endsAt;
  final int? capacity;
  final int goingCount;
  final bool going;

  const GymEvent({
    required this.id,
    required this.title,
    required this.status,
    this.description,
    this.location,
    required this.startsAt,
    this.endsAt,
    this.capacity,
    this.goingCount = 0,
    this.going = false,
  });

  bool get cancelled => status == 'cancelled';
  bool get full => capacity != null && goingCount >= capacity!;

  factory GymEvent.fromJson(Map<String, dynamic> j) => GymEvent(
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        status: '${j['status'] ?? 'scheduled'}',
        description: j['description']?.toString(),
        location: j['location']?.toString(),
        startsAt: parseApiDateTime(j['starts_at']) ?? DateTime.now(),
        endsAt: parseApiDateTime(j['ends_at']),
        capacity: (j['capacity'] as num?)?.toInt(),
        goingCount: (j['going_count'] as num?)?.toInt() ?? 0,
        going: j['my_rsvp'] == true,
      );
}

typedef EventGuest = ({String name, String? phone, String? avatarUrl});

/// 'upcoming' or 'past'.
final gymEventsProvider = FutureProvider.autoDispose.family<List<GymEvent>, String>((ref, scope) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get<List<dynamic>>('/events', queryParameters: {'scope': scope});
  return (res.data ?? const []).whereType<Map<String, dynamic>>().map(GymEvent.fromJson).toList();
});

final eventGuestsProvider = FutureProvider.autoDispose.family<List<EventGuest>, String>((ref, id) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get<List<dynamic>>('/events/$id/attendees');
  return [
    for (final j in (res.data ?? const []).whereType<Map<String, dynamic>>())
      (
        name: '${j['name']}',
        phone: j['phone']?.toString(),
        avatarUrl: AppConfig.resolveMediaUrl(j['avatar_url']?.toString()),
      ),
  ];
});

class EventActions {
  final Ref _ref;
  EventActions(this._ref);

  void _refresh() {
    _ref.invalidate(gymEventsProvider('upcoming'));
    _ref.invalidate(gymEventsProvider('past'));
  }

  /// A null [id] creates the event.
  Future<void> save(String? id, Map<String, dynamic> body) async {
    final api = _ref.read(apiClientProvider);
    if (id == null) {
      await api.post('/events', data: body);
    } else {
      await api.put('/events/$id', data: body);
    }
    _refresh();
  }

  Future<void> cancel(String id) async {
    await _ref.read(apiClientProvider).post('/events/$id/cancel');
    _refresh();
  }

  Future<void> rsvp(String id, bool going) async {
    await _ref.read(apiClientProvider).post('/events/$id/rsvp', data: {'going': going});
    _refresh();
  }
}

final eventActionsProvider = Provider<EventActions>((ref) => EventActions(ref));
