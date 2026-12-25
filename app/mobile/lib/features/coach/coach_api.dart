import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_time.dart';
import '../../core/providers/api_provider.dart';
import '../../core/providers/smooth_cache.dart';

typedef Json = Map<String, dynamic>;

DateTime? _local(Object? v) => parseApiDateTime(v)?.toLocal();

/// One session of a solo trainer, as the trainer (`/coach/today`) or the client (`/appointments`) sees it.
class CoachSession {
  final String id;
  final String title;
  final DateTime startsAt;
  final int minutes;
  final String status; // SCHEDULED | COMPLETED | CANCELLED | NO_SHOW
  final String? location;
  final String? meetingLink;
  final DateTime? joinOpensAt;
  final String? memberId;
  final String? memberName;
  final String? memberPhone;
  final String? trainerName;

  const CoachSession({
    required this.id,
    required this.title,
    required this.startsAt,
    this.minutes = 60,
    this.status = 'SCHEDULED',
    this.location,
    this.meetingLink,
    this.joinOpensAt,
    this.memberId,
    this.memberName,
    this.memberPhone,
    this.trainerName,
  });

  bool get online => meetingLink != null;
  bool get scheduled => status == 'SCHEDULED';
  DateTime get endsAt => startsAt.add(Duration(minutes: minutes));

  /// The call can be joined from 15 minutes before the start until the session is over.
  bool canJoin(DateTime now) =>
      online && scheduled && !now.isBefore(joinOpensAt ?? startsAt.subtract(const Duration(minutes: 15))) && now.isBefore(endsAt);

  factory CoachSession.fromJson(Json j) => CoachSession(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        startsAt: _local(j['starts_at'] ?? j['scheduled_at']) ?? DateTime.now(),
        minutes: (j['duration_minutes'] as num?)?.toInt() ?? 60,
        status: '${j['status'] ?? 'SCHEDULED'}'.split('.').last.toUpperCase(),
        location: j['location'] as String?,
        meetingLink: j['meeting_link'] as String?,
        joinOpensAt: _local(j['join_opens_at']),
        memberId: j['member_id'] as String?,
        memberName: j['member_name'] as String?,
        memberPhone: j['member_phone'] as String?,
        trainerName: j['trainer_name'] as String?,
      );
}

/// What needs the trainer today (`GET /coach/today`).
class CoachToday {
  final List<CoachSession> sessions;
  final int activeClients;
  final List<Json> plansEnding;
  final List<Json> feesDue;
  final num feesDueTotal;
  final num collectedThisMonth;
  final int joinRequests;
  final int formChecks;

  const CoachToday({
    this.sessions = const [],
    this.activeClients = 0,
    this.plansEnding = const [],
    this.feesDue = const [],
    this.feesDueTotal = 0,
    this.collectedThisMonth = 0,
    this.joinRequests = 0,
    this.formChecks = 0,
  });

  bool get nothingWaiting => plansEnding.isEmpty && feesDue.isEmpty && joinRequests == 0 && formChecks == 0;

  factory CoachToday.fromJson(Json j) => CoachToday(
        sessions: [for (final s in _list(j['sessions'])) CoachSession.fromJson(s)],
        activeClients: (j['active_clients'] as num?)?.toInt() ?? 0,
        plansEnding: _list(j['plans_ending']),
        feesDue: _list(j['fees_due']),
        feesDueTotal: j['fees_due_total'] as num? ?? 0,
        collectedThisMonth: j['collected_this_month'] as num? ?? 0,
        joinRequests: (j['join_requests'] as num?)?.toInt() ?? 0,
        formChecks: (j['form_checks'] as num?)?.toInt() ?? 0,
      );
}

List<Json> _list(Object? v) => [for (final e in (v as List?) ?? const []) if (e is Map) Json.from(e)];

final coachTodayProvider = FutureProvider.autoDispose<CoachToday>((ref) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get<dynamic>('/coach/today');
  return CoachToday.fromJson(Json.from(res.data as Map));
});

final coachSettingsProvider = FutureProvider.autoDispose<Json>((ref) async {
  ref.smooth();
  return Json.from((await ref.watch(apiClientProvider).get<dynamic>('/coach/settings')).data as Map);
});

final sentInvitesProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  final res = await ref.watch(apiClientProvider).get<dynamic>('/invitations/sent-invites');
  return _list((res.data as Map)['items']);
});

/// Sessions the server lets this person see: a trainer's own calendar, or a client's bookings.
final coachSessionsProvider = FutureProvider.autoDispose<List<CoachSession>>((ref) async {
  ref.smooth();
  // A month back and two ahead, so the calendar's past weeks aren't empty.
  final now = DateTime.now();
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  final res = await ref.watch(apiClientProvider).get<dynamic>('/appointments', queryParameters: {
    'start': day(now.subtract(const Duration(days: 30))),
    'end': day(now.add(const Duration(days: 60))),
  });
  return [for (final s in _list(res.data)) CoachSession.fromJson(s)]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
});

final injuriesProvider = FutureProvider.autoDispose.family<String?, String>((ref, memberId) async {
  final res = await ref.watch(apiClientProvider).get<dynamic>('/coach/clients/$memberId/injuries');
  return (res.data as Map)['injuries'] as String?;
});
