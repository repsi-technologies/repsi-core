import '../../../core/providers/smooth_cache.dart';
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

  /// GET /fitness/programs/{id} (ProgramDetailResponse): the version being edited, with its days.
  Future<ProgramDetail> program(String id) async => ProgramDetail.fromJson(
      (await _api.get<Map<String, dynamic>>('/fitness/programs/${Uri.encodeComponent(id)}')).data!);

  /// POST /fitness/programs, or PUT /fitness/programs/{id} (ProgramSave).
  Future<GymProgram> saveProgram(String? id, Map<String, dynamic> body) async {
    final res = id == null
        ? await _api.post<Map<String, dynamic>>('/fitness/programs', data: body)
        : await _api.put<Map<String, dynamic>>('/fitness/programs/${Uri.encodeComponent(id)}', data: body);
    return GymProgram.fromJson(res.data!);
  }

  /// GET /fitness/exercises (ExerciseListResponse): REPSI's exercises plus this gym's own.
  Future<({List<GymExercise> items, int total})> exercises({
    String search = '',
    String? category,
    bool gymOnly = false,
    bool includeArchived = false,
    int page = 1,
  }) async {
    final res = await _api.get<Map<String, dynamic>>('/fitness/exercises', queryParameters: {
      if (search.isNotEmpty) 'search': search,
      if (category != null) 'category': category,
      if (gymOnly) 'scope': 'gym',
      if (includeArchived) 'include_archived': true,
      'page': page,
      'page_size': 50,
    });
    return (
      items: ((res.data?['items'] as List?) ?? const [])
          .map((e) => GymExercise(Map<String, dynamic>.from(e as Map)))
          .toList(),
      total: (res.data?['total'] as num?)?.toInt() ?? 0,
    );
  }

  /// POST /fitness/exercises, or PUT /fitness/exercises/{id}. The PUT replaces the whole exercise, so
  /// everything this form does not show (muscles, safety tips…) is sent back unchanged.
  Future<GymExercise> saveExercise(GymExercise? current, Map<String, dynamic> changes) async {
    if (current == null) {
      return GymExercise((await _api.post<Map<String, dynamic>>('/fitness/exercises', data: changes)).data!);
    }
    final body = {for (final k in GymExercise.editable) k: current.raw[k], ...changes};
    return GymExercise(
        (await _api.put<Map<String, dynamic>>('/fitness/exercises/${Uri.encodeComponent(current.id)}', data: body))
            .data!);
  }

  /// POST /fitness/exercises/{id}/archive | restore
  Future<void> setExerciseArchived(String id, bool archived) => _api.post<Map<String, dynamic>>(
      '/fitness/exercises/${Uri.encodeComponent(id)}/${archived ? 'archive' : 'restore'}');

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

// The values the API accepts (schemas/fitness.py).
const exerciseCategories = ['chest', 'back', 'legs', 'shoulders', 'arms', 'core', 'full_body', 'cardio', 'mobility'];
const exerciseEquipment = [
  'bodyweight', 'barbell', 'dumbbell', 'kettlebell', 'cable', 'machine', 'bench', 'squat_rack', //
  'pull_up_bar', 'resistance_band', 'medicine_ball', 'treadmill', 'rower', 'bike', 'other',
];
const workoutLevels = ['beginner', 'intermediate', 'advanced'];
const programGoals = ['general_fitness', 'strength', 'hypertrophy', 'fat_loss', 'endurance', 'mobility', 'rehab'];
const trackingLabels = {
  'weight_reps': 'Weight and reps',
  'reps': 'Reps only',
  'duration': 'Time',
  'distance': 'Distance',
  'duration_distance': 'Time and distance',
};

/// One exercise as the API returns it. [raw] keeps every field, so editing never drops one.
class GymExercise {
  const GymExercise(this.raw);
  final Map<String, dynamic> raw;

  /// ExerciseBase in schemas/fitness.py.
  static const editable = [
    'name', 'description', 'category', 'movement_pattern', 'primary_muscles', 'secondary_muscles', 'equipment', //
    'difficulty', 'exercise_type', 'tracking_type', 'instructions', 'breathing', 'safety_tips', 'common_mistakes',
    'media_type', 'media_url',
  ];

  String get id => raw['id'].toString();
  String get name => raw['name']?.toString() ?? '';
  String get category => raw['category']?.toString() ?? '';
  String get difficulty => raw['difficulty']?.toString() ?? 'beginner';
  String get trackingType => raw['tracking_type']?.toString() ?? 'weight_reps';
  List<String> get equipment => ((raw['equipment'] as List?) ?? const []).map((e) => '$e').toList();
  bool get isGymOwned => raw['scope'] == 'gym';
  bool get isArchived => raw['status'] == 'archived';
  bool get canEdit => raw['can_edit'] == true;
}

/// 60.0 -> "60", 22.5 -> "22.5", null -> "".
String plainNumber(Object? v) => v is num ? (v == v.roundToDouble() ? '${v.toInt()}' : '$v') : '';

/// One exercise inside a program day. [fields] are the ItemIn fields of schemas/fitness.py.
class ProgramItem {
  const ProgramItem({required this.exerciseName, required this.trackingType, required this.fields});
  final String exerciseName;
  final String trackingType;
  final Map<String, dynamic> fields;

  static const _keys = [
    'exercise_id', 'section', 'group_type', 'group_label', 'sets', 'reps_min', 'reps_max', //
    'target_weight_kg', 'duration_seconds', 'distance_m', 'rest_seconds', 'tempo', 'notes',
  ];

  factory ProgramItem.fromJson(Map<String, dynamic> j) => ProgramItem(
        exerciseName: j['exercise_name']?.toString() ?? 'Exercise',
        trackingType: j['tracking_type']?.toString() ?? 'weight_reps',
        fields: {for (final k in _keys) k: j[k]},
      );

  /// A sensible starting point for a newly added exercise; the owner changes it from there.
  factory ProgramItem.forExercise(GymExercise e) => ProgramItem(
        exerciseName: e.name,
        trackingType: e.trackingType,
        fields: {
          'exercise_id': e.id,
          'section': 'main',
          ...switch (e.trackingType) {
            'duration' => {'sets': 3, 'duration_seconds': 30, 'rest_seconds': 30},
            'distance' => {'distance_m': 1000},
            'duration_distance' => {'duration_seconds': 600},
            _ => {'sets': 3, 'reps_min': 8, 'reps_max': 12, 'rest_seconds': 60},
          },
        },
      );

  ProgramItem withFields(Map<String, dynamic> changes) =>
      ProgramItem(exerciseName: exerciseName, trackingType: trackingType, fields: {...fields, ...changes});

  String get summary {
    final lo = fields['reps_min'], hi = fields['reps_max'], sets = fields['sets'];
    final reps = lo == null ? null : (hi == null || hi == lo ? '$lo reps' : '$lo to $hi reps');
    final time = fields['duration_seconds'] as num?;
    return [
      if (sets != null) sets == 1 ? '1 set' : '$sets sets',
      if (reps != null) reps,
      if (fields['target_weight_kg'] != null) '${plainNumber(fields['target_weight_kg'])} kg',
      if (time != null) time >= 60 && time % 60 == 0 ? '${time ~/ 60} min' : '${time.toInt()} sec',
      if (fields['distance_m'] != null) '${plainNumber(fields['distance_m'])} m',
      if (fields['rest_seconds'] != null) '${fields['rest_seconds']} sec rest',
      if (fields['group_label'] != null) '${fields['group_type'] == 'circuit' ? 'circuit' : 'superset'} ${fields['group_label']}',
    ].join(', ');
  }
}

/// A day of a program while it is being edited.
class ProgramDay {
  ProgramDay({required this.name, this.isRest = false, this.notes, List<ProgramItem>? items}) : items = items ?? [];
  String name;
  bool isRest;
  final String? notes;
  final List<ProgramItem> items;

  ProgramDay copy() => ProgramDay(name: '$name copy', isRest: isRest, notes: notes, items: [...items]);

  factory ProgramDay.fromJson(Map<String, dynamic> j) => ProgramDay(
        name: j['name']?.toString() ?? 'Day',
        isRest: j['is_rest_day'] == true,
        notes: j['notes']?.toString(),
        items: ((j['items'] as List?) ?? const [])
            .map((e) => ProgramItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'is_rest_day': isRest,
        'notes': notes,
        'items': [for (final i in items) i.fields],
      };
}

class ProgramDetail {
  const ProgramDetail({
    required this.name,
    this.description,
    this.objective,
    required this.difficulty,
    this.durationWeeks,
    required this.days,
  });

  final String name;
  final String? description;
  final String? objective;
  final String difficulty;
  final int? durationWeeks;
  final List<ProgramDay> days;

  factory ProgramDetail.fromJson(Map<String, dynamic> j) => ProgramDetail(
        name: j['name']?.toString() ?? '',
        description: j['description']?.toString(),
        objective: j['objective']?.toString(),
        difficulty: j['difficulty']?.toString() ?? 'beginner',
        durationWeeks: (j['duration_weeks'] as num?)?.toInt(),
        days: ((j['days'] as List?) ?? const [])
            .map((e) => ProgramDay.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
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
    FutureProvider.autoDispose<TrainingOverview>((ref) => (ref..smooth()).watch(ownerWorkoutsApiProvider).overview());

/// Programs by status filter (null = all non-archived and archived alike, as the API returns them).
final ownerProgramsProvider = FutureProvider.autoDispose
    .family<List<GymProgram>, String?>((ref, status) => (ref..smooth()).watch(ownerWorkoutsApiProvider).programs(status: status));

final ownerWorkoutTemplatesProvider =
    FutureProvider.autoDispose<List<WorkoutTemplate>>((ref) => (ref..smooth()).watch(ownerWorkoutsApiProvider).templates());
