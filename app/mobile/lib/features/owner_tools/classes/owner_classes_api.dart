import '../../../core/providers/smooth_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';

final _day = DateFormat('yyyy-MM-dd');

DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

/// A class type (`ClassResponse` in app/api/app/api/v1/classes.py).
class GymClassType {
  final String id;
  final String name;
  final String category;
  final int capacity;
  final String? room;
  final String? trainerId;
  final int durationMinutes;
  final String? description;
  final int bookingOpenHours;
  final int cancelCutoffHours;
  final bool waitlistEnabled;
  final bool isActive;

  const GymClassType({
    required this.id,
    required this.name,
    this.category = 'Strength',
    this.capacity = 20,
    this.room,
    this.trainerId,
    this.durationMinutes = 60,
    this.description,
    this.bookingOpenHours = 168,
    this.cancelCutoffHours = 2,
    this.waitlistEnabled = true,
    this.isActive = true,
  });

  factory GymClassType.fromJson(Map<String, dynamic> j) => GymClassType(
        id: j['id'].toString(),
        name: (j['name'] as String?) ?? 'Class',
        category: (j['category'] as String?) ?? '',
        capacity: (j['capacity'] as num?)?.toInt() ?? 20,
        room: j['room'] as String?,
        trainerId: j['trainer_id'] as String?,
        durationMinutes: (j['duration_minutes'] as num?)?.toInt() ?? 60,
        description: j['description'] as String?,
        bookingOpenHours: (j['booking_open_hours'] as num?)?.toInt() ?? 168,
        cancelCutoffHours: (j['cancel_cutoff_hours'] as num?)?.toInt() ?? 2,
        waitlistEnabled: j['waitlist_enabled'] != false,
        isActive: j['is_active'] != false,
      );
}

/// One scheduled occurrence of a class (`_session_view`).
class GymClassSession {
  final String id;
  final String classId;
  final String className;
  final String? category;
  final String? trainerId;
  final DateTime startsAt;
  final DateTime endsAt;
  final int capacity;
  final String? room;
  final String status; // scheduled, cancelled, completed
  final int booked;
  final int waitlisted;
  final int spotsLeft;

  const GymClassSession({
    required this.id,
    required this.classId,
    required this.className,
    this.category,
    this.trainerId,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    this.room,
    this.status = 'scheduled',
    this.booked = 0,
    this.waitlisted = 0,
    this.spotsLeft = 0,
  });

  factory GymClassSession.fromJson(Map<String, dynamic> j) {
    final start = _date(j['starts_at']) ?? DateTime.now();
    return GymClassSession(
      id: j['id'].toString(),
      classId: j['class_id'].toString(),
      className: (j['class_name'] as String?) ?? 'Class',
      category: j['category'] as String?,
      trainerId: j['trainer_id'] as String?,
      startsAt: start,
      endsAt: _date(j['ends_at']) ?? start.add(const Duration(hours: 1)),
      capacity: (j['capacity'] as num?)?.toInt() ?? 0,
      room: j['room'] as String?,
      status: (j['status'] as String?) ?? 'scheduled',
      booked: (j['booked'] as num?)?.toInt() ?? 0,
      waitlisted: (j['waitlisted'] as num?)?.toInt() ?? 0,
      spotsLeft: (j['spots_left'] as num?)?.toInt() ?? 0,
    );
  }
}

/// A member's place in a session (`_booking_view`).
class GymClassBooking {
  final String id;
  final String memberId;
  final String memberName;
  final String status; // booked, waitlisted, cancelled, attended, no_show
  final int? waitlistPosition;
  final bool lateCancel;
  final DateTime? checkedInAt;

  const GymClassBooking({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.status,
    this.waitlistPosition,
    this.lateCancel = false,
    this.checkedInAt,
  });

  factory GymClassBooking.fromJson(Map<String, dynamic> j) => GymClassBooking(
        id: j['id'].toString(),
        memberId: j['member_id'].toString(),
        memberName: (j['member_name'] as String?)?.trim().isNotEmpty == true ? (j['member_name'] as String).trim() : 'Member',
        status: (j['status'] as String?) ?? 'booked',
        waitlistPosition: (j['waitlist_position'] as num?)?.toInt(),
        lateCancel: j['late_cancel'] == true,
        checkedInAt: _date(j['checked_in_at']),
      );
}

/// Classes, sessions and bookings: the same `/classes/*` endpoints the web dashboard uses
/// (`bookingApi` in app/web/lib/operations-api.ts, app/api/app/api/v1/classes.py).
class OwnerClassesApi {
  final ApiClient _api;
  OwnerClassesApi(this._api);

  /// GET /classes/
  Future<List<GymClassType>> classes() async {
    final res = await _api.get<List<dynamic>>('/classes/', queryParameters: {'include_inactive': false});
    return (res.data ?? const []).map((e) => GymClassType.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// POST /classes/ (`ClassCreate`).
  Future<void> createClass(Map<String, dynamic> body) =>
      _api.post<Map<String, dynamic>>('/classes/', data: {'schedule': '', ...body});

  /// PATCH /classes/{id} (`ClassUpdate`).
  Future<void> updateClass(String id, Map<String, dynamic> body) =>
      _api.patch<Map<String, dynamic>>('/classes/$id', data: body);

  /// POST /classes/{id}/sessions (`SessionCreate`): one session or a weekly series.
  /// Returns how many sessions were created.
  Future<int> createSessions(String classId, Map<String, dynamic> body) async {
    final res = await _api.post<List<dynamic>>('/classes/$classId/sessions', data: body);
    return res.data?.length ?? 0;
  }

  /// GET /classes/sessions?start&end (dates in the gym's time zone, cancelled ones hidden).
  Future<List<GymClassSession>> sessions({required DateTime start, required DateTime end}) async {
    final res = await _api.get<List<dynamic>>('/classes/sessions',
        queryParameters: {'start': _day.format(start), 'end': _day.format(end)});
    return (res.data ?? const []).map((e) => GymClassSession.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// POST /classes/sessions/{id}/cancel (`CancelRequest`, reason 3-255 chars). Booked members are told.
  Future<void> cancelSession(String sessionId, String reason) =>
      _api.post<Map<String, dynamic>>('/classes/sessions/$sessionId/cancel', data: {'reason': reason});

  /// GET /classes/sessions/{id}/bookings
  Future<List<GymClassBooking>> bookings(String sessionId) async {
    final res = await _api.get<List<dynamic>>('/classes/sessions/$sessionId/bookings');
    return (res.data ?? const []).map((e) => GymClassBooking.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// POST /classes/sessions/{id}/book (`BookRequest`): staff booking for a member.
  Future<GymClassBooking> book(String sessionId, String memberId) async {
    final res = await _api.post<Map<String, dynamic>>('/classes/sessions/$sessionId/book',
        data: {'member_id': memberId, 'override_rules': false});
    return GymClassBooking.fromJson(res.data!);
  }

  /// POST /classes/bookings/{id}/cancel (`BookingCancel`).
  Future<void> cancelBooking(String bookingId, {String reason = 'Cancelled by staff'}) =>
      _api.post<Map<String, dynamic>>('/classes/bookings/$bookingId/cancel', data: {'reason': reason});

  /// POST /classes/bookings/{id}/check-in
  Future<void> checkIn(String bookingId) => _api.post<Map<String, dynamic>>('/classes/bookings/$bookingId/check-in');
}

final ownerClassesApiProvider = Provider<OwnerClassesApi>((ref) => OwnerClassesApi(ref.watch(apiClientProvider)));

final ownerClassTypesProvider =
    FutureProvider.autoDispose<List<GymClassType>>((ref) => (ref..smooth()).watch(ownerClassesApiProvider).classes());

/// Sessions for today and the next 14 days, like the web page.
final ownerUpcomingSessionsProvider = FutureProvider.autoDispose<List<GymClassSession>>((ref) {
  ref.smooth();
  final today = DateTime.now();
  return ref.watch(ownerClassesApiProvider).sessions(start: today, end: today.add(const Duration(days: 14)));
});

final ownerSessionBookingsProvider = FutureProvider.autoDispose.family<List<GymClassBooking>, String>(
    (ref, sessionId) => (ref..smooth()).watch(ownerClassesApiProvider).bookings(sessionId));
