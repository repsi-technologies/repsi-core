import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';

/// The gym's training hub: overview, programs, templates and bulk assignment
/// (app/api/app/api/v1/fitness.py, schemas/fitness.py). Permissions and member ownership are
/// enforced by FitnessService on the server.
class OwnerWorkoutsApi {
  OwnerWorkoutsApi(this._api);
  final ApiClient _api;

  /// GET /fitness/overview (OverviewResponse)
  Future<TrainingOverview> overview() async =>
      TrainingOverview.fromJson((await _api.get<Map<String, dynamic>>('/fitness/overview')).data!);

  /// GET /fitness/programs?status=&search=&page_size= (ProgramListResponse). Note the query
  /// parameter is `status` (alias of status_filter in the route).
  Future<List<GymProgram>> programs({String? status, String? search}) async {
    final res = await _api.get<Map<String, dynamic>>('/fitness/programs', queryParameters: {
      if (status != null) 'status': status,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      'page_size': 100,
    });
    return ((res.data?['items'] as List?) ?? const [])
        .map((e) => GymProgram.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// POST /fitness/programs/{id}/publish | duplicate | archive | restore
  Future<GymProgram> action(String programId, String action) async => GymProgram.fromJson(
      (await _api.post<Map<String, dynamic>>('/fitness/programs/${Uri.encodeComponent(programId)}/$action')).data!);

  /// GET /fitness/templates: the built-in template catalogue.
  Future<List<WorkoutTemplate>> templates() async {
    final res = await _api.get<List<dynamic>>('/fitness/templates');
    return (res.data ?? const []).map((e) => WorkoutTemplate.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// POST /fitness/templates/{key}/instantiate: copies a template into the gym's programs.
  Future<GymProgram> useTemplate(String key) async => GymProgram.fromJson(
      (await _api.post<Map<String, dynamic>>('/fitness/templates/${Uri.encodeComponent(key)}/instantiate')).data!);

  /// POST /fitness/assignments (AssignmentCreate) -> BulkAssignResult {created, skipped}.
  Future<({int created, List<String> skipped})> assign({
    required String programId,
    required List<String> memberIds,
    required DateTime startDate,
    List<int> weekdays = const [],
    String? notes,
  }) async {
    final res = await _api.post<Map<String, dynamic>>('/fitness/assignments', data: {
      'program_id': programId,
      'member_ids': memberIds,
      'start_date': _date(startDate),
      'schedule_weekdays': weekdays,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    });
    final data = res.data ?? const {};
    return (
      created: ((data['created'] as List?) ?? const []).length,
      skipped: ((data['skipped'] as List?) ?? const [])
          .whereType<Map>()
          .map((m) => '${m['member_name'] ?? 'Member'}: ${m['reason'] ?? 'skipped'}')
          .toList(),
    );
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class OverviewMemberRow {
  const OverviewMemberRow({
    required this.memberId,
    required this.memberName,
    this.trainerName,
    required this.activeAssignments,
    required this.completed30d,
    required this.missed30d,
    this.adherencePct,
    this.lastSessionDate,
  });

  final String memberId;
  final String memberName;
  final String? trainerName;
  final int activeAssignments;
  final int completed30d;
  final int missed30d;
  final double? adherencePct;
  final DateTime? lastSessionDate;

  factory OverviewMemberRow.fromJson(Map<String, dynamic> j) => OverviewMemberRow(
        memberId: j['member_id'].toString(),
        memberName: j['member_name']?.toString() ?? 'Member',
        trainerName: j['trainer_name']?.toString(),
        activeAssignments: (j['active_assignments'] as num?)?.toInt() ?? 0,
        completed30d: (j['completed_30d'] as num?)?.toInt() ?? 0,
        missed30d: (j['missed_30d'] as num?)?.toInt() ?? 0,
        adherencePct: (j['adherence_pct'] as num?)?.toDouble(),
        lastSessionDate: DateTime.tryParse(j['last_session_date']?.toString() ?? ''),
      );
}

class TrainingOverview {
  const TrainingOverview({
    required this.scope,
    required this.activeAssignments,
    required this.membersWithPlans,
    required this.sessionsCompleted30d,
    required this.sessionsMissed30d,
    this.adherencePct,
    required this.members,
  });

  final String scope;
  final int activeAssignments;
  final int membersWithPlans;
  final int sessionsCompleted30d;
  final int sessionsMissed30d;
  final double? adherencePct;
  final List<OverviewMemberRow> members;

  factory TrainingOverview.fromJson(Map<String, dynamic> j) => TrainingOverview(
        scope: j['scope']?.toString() ?? 'gym',
        activeAssignments: (j['active_assignments'] as num?)?.toInt() ?? 0,
        membersWithPlans: (j['members_with_plans'] as num?)?.toInt() ?? 0,
        sessionsCompleted30d: (j['sessions_completed_30d'] as num?)?.toInt() ?? 0,
        sessionsMissed30d: (j['sessions_missed_30d'] as num?)?.toInt() ?? 0,
        adherencePct: (j['adherence_pct'] as num?)?.toDouble(),
        members: ((j['members'] as List?) ?? const [])
            .map((e) => OverviewMemberRow.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class GymProgram {
  const GymProgram({
    required this.id,
    required this.name,
    this.description,
    this.objective,
    required this.difficulty,
    this.durationWeeks,
    required this.status,
    this.createdByName,
    this.currentVersionId,
    required this.hasUnpublishedChanges,
    required this.trainingDays,
    required this.exerciseCount,
    required this.activeAssignments,
    required this.canEdit,
  });

  final String id;
  final String name;
  final String? description;
  final String? objective;
  final String difficulty;
  final int? durationWeeks;
  final String status; // draft | published | archived
  final String? createdByName;
  final String? currentVersionId;
  final bool hasUnpublishedChanges;
  final int trainingDays;
  final int exerciseCount;
  final int activeAssignments;
  final bool canEdit;

  bool get isArchived => status == 'archived';

  /// Assignments pin a published version, so a never-published draft cannot be assigned.
  bool get canAssign => !isArchived && currentVersionId != null;

  factory GymProgram.fromJson(Map<String, dynamic> j) => GymProgram(
        id: j['id'].toString(),
        name: j['name']?.toString() ?? '',
        description: j['description']?.toString(),
        objective: j['objective']?.toString(),
        difficulty: j['difficulty']?.toString() ?? 'beginner',
        durationWeeks: (j['duration_weeks'] as num?)?.toInt(),
        status: j['status']?.toString() ?? 'draft',
        createdByName: j['created_by_name']?.toString(),
        currentVersionId: j['current_version_id']?.toString(),
        hasUnpublishedChanges: j['has_unpublished_changes'] == true,
        trainingDays: (j['training_days'] as num?)?.toInt() ?? 0,
        exerciseCount: (j['exercise_count'] as num?)?.toInt() ?? 0,
        activeAssignments: (j['active_assignments'] as num?)?.toInt() ?? 0,
        canEdit: j['can_edit'] == true,
      );
}

class TemplateDay {
  const TemplateDay({required this.name, required this.exercises});
  final String name;
  final List<String> exercises;
}

class WorkoutTemplate {
  const WorkoutTemplate({
    required this.key,
    required this.name,
    this.description,
    this.objective,
    required this.difficulty,
    this.durationWeeks,
    this.badge,
    required this.trainingDays,
    required this.exerciseCount,
    required this.days,
  });

  final String key;
  final String name;
  final String? description;
  final String? objective;
  final String difficulty;
  final int? durationWeeks;
  final String? badge;
  final int trainingDays;
  final int exerciseCount;
  final List<TemplateDay> days;

  factory WorkoutTemplate.fromJson(Map<String, dynamic> j) => WorkoutTemplate(
        key: j['key'].toString(),
        name: j['name']?.toString() ?? '',
        description: j['description']?.toString(),
        objective: j['objective']?.toString(),
        difficulty: j['difficulty']?.toString() ?? 'beginner',
        durationWeeks: (j['duration_weeks'] as num?)?.toInt(),
        badge: j['badge']?.toString(),
        trainingDays: (j['training_days'] as num?)?.toInt() ?? 0,
        exerciseCount: (j['exercise_count'] as num?)?.toInt() ?? 0,
        days: ((j['days'] as List?) ?? const []).whereType<Map>().map((d) {
          final ex = ((d['exercises'] as List?) ?? const []).whereType<Map>().map((e) {
            final sets = e['sets'];
            final lo = e['reps_min'];
            final hi = e['reps_max'];
            final reps = lo == null ? '' : (hi == null || hi == lo ? '$lo' : '$lo–$hi');
            final scheme = sets == null ? '' : ' · $sets${reps.isEmpty ? ' sets' : ' × $reps'}';
            return '${e['name'] ?? ''}$scheme';
          }).toList();
          return TemplateDay(name: d['name']?.toString() ?? 'Day', exercises: ex);
        }).toList(),
      );
}

final ownerWorkoutsApiProvider = Provider<OwnerWorkoutsApi>((ref) => OwnerWorkoutsApi(ref.watch(apiClientProvider)));

final ownerTrainingOverviewProvider =
    FutureProvider.autoDispose<TrainingOverview>((ref) => ref.watch(ownerWorkoutsApiProvider).overview());

/// Programs by status filter (null = all non-archived and archived alike, as the API returns them).
final ownerProgramsProvider = FutureProvider.autoDispose
    .family<List<GymProgram>, String?>((ref, status) => ref.watch(ownerWorkoutsApiProvider).programs(status: status));

final ownerWorkoutTemplatesProvider =
    FutureProvider.autoDispose<List<WorkoutTemplate>>((ref) => ref.watch(ownerWorkoutsApiProvider).templates());
