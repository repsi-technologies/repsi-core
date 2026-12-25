import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/storage_provider.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../data/personal_repository.dart';
import '../providers/personal_provider.dart';

class _SetEntry {
  final TextEditingController reps;
  final TextEditingController weight;
  String setType; // working | warmup | dropset | failure
  bool completed;

  _SetEntry({
    String repsText = '10',
    String weightText = '20',
    this.setType = 'working',
    this.completed = true,
  })  : reps = TextEditingController(text: repsText),
        weight = TextEditingController(text: weightText);

  void dispose() {
    reps.dispose();
    weight.dispose();
  }
}

class _StrengthExerciseEntry {
  final String? exerciseId;
  final TextEditingController nameCtrl;
  final List<_SetEntry> sets;
  Map<String, dynamic>? previous;

  _StrengthExerciseEntry({
    this.exerciseId,
    required String initialName,
    List<_SetEntry>? initialSets,
  })  : nameCtrl = TextEditingController(text: initialName),
        sets = initialSets ?? [_SetEntry(), _SetEntry(), _SetEntry()];

  void dispose() {
    nameCtrl.dispose();
    for (final s in sets) {
      s.dispose();
    }
  }
}

/// Multi-activity & Hevy-style strength workout logger supporting:
/// - Offline-first queuing (`client_ref`)
/// - Auto-saved in-progress workout draft recovery
/// - Warmup / Working / Drop / Failure set tags
/// - Previous-session comparison & Progressive Overload summary
/// - Integrated rest timer (+15s / -15s / Skip)
class ActivityLoggerView extends ConsumerStatefulWidget {
  final String initialActivityType;
  final String? initialTitle;
  final String? planId;
  final List<Map<String, dynamic>>? initialExercises;

  const ActivityLoggerView({
    super.key,
    this.initialActivityType = 'strength',
    this.initialTitle,
    this.planId,
    this.initialExercises,
  });

  @override
  ConsumerState<ActivityLoggerView> createState() => _ActivityLoggerViewState();
}

class _ActivityLoggerViewState extends ConsumerState<ActivityLoggerView> {
  static const _draftKey = 'repsi_active_workout_draft';
  static const _types = [
    ('strength', 'Strength', LucideIcons.dumbbell),
    ('running', 'Running', LucideIcons.footprints),
    ('walking', 'Walking', LucideIcons.footprints),
    ('cycling', 'Cycling', LucideIcons.bike),
    ('swimming', 'Swimming', LucideIcons.waves),
    ('yoga', 'Yoga', LucideIcons.sparkles),
    ('hiit', 'HIIT', LucideIcons.zap),
    ('sports', 'Sports', LucideIcons.trophy),
    ('custom', 'Custom', LucideIcons.plus),
  ];

  late String _activityType;
  late TextEditingController _titleCtrl;
  final _durationMinCtrl = TextEditingController(text: '35');
  final _distanceKmCtrl = TextEditingController();
  final _lapsCtrl = TextEditingController();
  final _sessionTypeCtrl = TextEditingController();
  final _caloriesCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  final List<_StrengthExerciseEntry> _exercises = [];
  bool _saving = false;
  int _restRemaining = 0;
  Timer? _restTimer;
  Timer? _draftTimer;
  final DateTime _sessionStartedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _activityType = widget.initialActivityType;
    _titleCtrl = TextEditingController(text: widget.initialTitle ?? _defaultTitleFor(_activityType));
    if (widget.initialExercises != null && widget.initialExercises!.isNotEmpty) {
      for (final ex in widget.initialExercises!) {
        final name = ex['name']?.toString() ?? 'Exercise';
        final targetSets = (ex['sets'] as num?)?.toInt() ?? 3;
        final targetWeight = ex['target_weight_kg']?.toString() ?? '20';
        final entry = _StrengthExerciseEntry(
          exerciseId: ex['exercise_id']?.toString(),
          initialName: name,
          initialSets: List.generate(targetSets.clamp(1, 10), (_) => _SetEntry(weightText: targetWeight)),
        );
        _exercises.add(entry);
        _loadPrevious(entry, ex['exercise_id']?.toString() ?? name);
      }
    } else if (_activityType == 'strength') {
      _exercises.add(_StrengthExerciseEntry(initialName: 'Barbell Squat'));
      _loadPrevious(_exercises.first, 'Barbell Squat');
    }

    Future.microtask(_checkForInterruptedDraft);
    _draftTimer = Timer.periodic(const Duration(seconds: 6), (_) => _saveDraftSilently());
  }

  Future<void> _checkForInterruptedDraft() async {
    if (widget.initialExercises != null) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs?.getString(_draftKey);
    if (raw == null || raw.isEmpty || !mounted) return;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final draftTitle = map['title']?.toString() ?? 'Previous Workout';
      final resume = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Resume Unfinished Workout?'),
          content: Text('You have an auto-saved workout "$draftTitle". Resume where you left off?'),
          actions: [
            TextButton(
              onPressed: () {
                prefs?.remove(_draftKey);
                Navigator.pop(ctx, false);
              },
              child: const Text('Discard'),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Resume')),
          ],
        ),
      );
      if (resume != true || !mounted) return;
      setState(() {
        _activityType = map['activity_type']?.toString() ?? _activityType;
        _titleCtrl.text = draftTitle;
        _durationMinCtrl.text = map['duration_min']?.toString() ?? '35';
        _notesCtrl.text = map['notes']?.toString() ?? '';
        for (final e in _exercises) {
          e.dispose();
        }
        _exercises.clear();
        for (final rawEx in (map['exercises'] as List? ?? const []).whereType<Map>()) {
          final sets = (rawEx['sets'] as List? ?? const [])
              .whereType<Map>()
              .map(
                (s) => _SetEntry(
                  repsText: s['reps']?.toString() ?? '10',
                  weightText: s['weight']?.toString() ?? '20',
                  setType: s['set_type']?.toString() ?? 'working',
                  completed: s['completed'] != false,
                ),
              )
              .toList();
          final entry = _StrengthExerciseEntry(
            exerciseId: rawEx['exercise_id']?.toString(),
            initialName: rawEx['name']?.toString() ?? '',
            initialSets: sets.isEmpty ? [_SetEntry()] : sets,
          );
          _exercises.add(entry);
          if (entry.nameCtrl.text.trim().isNotEmpty) {
            _loadPrevious(entry, entry.exerciseId ?? entry.nameCtrl.text.trim());
          }
        }
      });
    } catch (_) {
      prefs?.remove(_draftKey);
    }
  }

  void _saveDraftSilently() {
    if (_saving) return;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs == null) return;
    final data = {
      'activity_type': _activityType,
      'title': _titleCtrl.text.trim(),
      'duration_min': _durationMinCtrl.text.trim(),
      'notes': _notesCtrl.text.trim(),
      'exercises': [
        for (final ex in _exercises)
          {
            'exercise_id': ex.exerciseId,
            'name': ex.nameCtrl.text.trim(),
            'sets': [
              for (final s in ex.sets)
                {
                  'reps': s.reps.text.trim(),
                  'weight': s.weight.text.trim(),
                  'set_type': s.setType,
                  'completed': s.completed,
                },
            ],
          },
      ],
    };
    prefs.setString(_draftKey, jsonEncode(data));
  }

  String _defaultTitleFor(String t) {
    return switch (t) {
      'running' => 'Outdoor Run',
      'walking' => 'Brisk Walk',
      'cycling' => 'Cycling Session',
      'swimming' => 'Pool Swim',
      'yoga' => 'Yoga Flow',
      'hiit' => 'HIIT Conditioning',
      'sports' => 'Sports Session',
      'custom' => 'Custom Training',
      _ => 'Strength Workout',
    };
  }

  Future<void> _loadPrevious(_StrengthExerciseEntry entry, String key) async {
    final prev = await ref.read(personalRepositoryProvider).fetchPreviousExercise(key);
    if (!mounted || prev == null || prev['found'] != true) return;
    setState(() => entry.previous = prev);
  }

  void _startRestTimer([int seconds = 60]) {
    _restTimer?.cancel();
    setState(() => _restRemaining = seconds.clamp(0, 600));
    if (_restRemaining == 0) return;
    _restTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _restRemaining <= 1) {
        t.cancel();
        if (mounted) setState(() => _restRemaining = 0);
      } else {
        setState(() => _restRemaining--);
      }
    });
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    _draftTimer?.cancel();
    _titleCtrl.dispose();
    _durationMinCtrl.dispose();
    _distanceKmCtrl.dispose();
    _lapsCtrl.dispose();
    _sessionTypeCtrl.dispose();
    _caloriesCtrl.dispose();
    _notesCtrl.dispose();
    for (final e in _exercises) {
      e.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    setState(() => _saving = true);

    final elapsedMin = DateTime.now().difference(_sessionStartedAt).inMinutes;
    final durationMin = int.tryParse(_durationMinCtrl.text.trim()) ?? (elapsedMin > 0 ? elapsedMin : 30);
    final distKm = double.tryParse(_distanceKmCtrl.text.trim());
    final laps = int.tryParse(_lapsCtrl.text.trim());
    final calories = double.tryParse(_caloriesCtrl.text.trim());

    final loggedSets = <Map<String, dynamic>>[];
    int totalCompletedSets = 0;
    int totalReps = 0;
    double topWeight = 0;
    final insights = <String>[];

    if (_activityType == 'strength') {
      for (final ex in _exercises) {
        final exName = ex.nameCtrl.text.trim();
        if (exName.isEmpty) continue;
        double exMaxWeight = 0;
        double exVolume = 0;
        for (var i = 0; i < ex.sets.length; i++) {
          final s = ex.sets[i];
          final r = int.tryParse(s.reps.text.trim()) ?? 0;
          final w = double.tryParse(s.weight.text.trim()) ?? 0.0;
          if (s.completed) {
            totalCompletedSets++;
            totalReps += r;
            if (s.setType != 'warmup') {
              exVolume += r * w;
              if (w > exMaxWeight) exMaxWeight = w;
              if (w > topWeight) topWeight = w;
            }
          }
          loggedSets.add({
            if (ex.exerciseId != null) 'exercise_id': ex.exerciseId,
            'exercise_name': exName,
            'set_number': i + 1,
            'set_type': s.setType,
            'reps': r,
            'weight_kg': w,
            'completed': s.completed,
          });
        }
        final prev = ex.previous;
        if (prev != null && prev['found'] == true) {
          final prevBest = (prev['best_weight_kg'] as num?)?.toDouble() ?? 0;
          final prevVol = (prev['total_volume_kg'] as num?)?.toDouble() ?? 0;
          if (exMaxWeight > prevBest && prevBest > 0) {
            insights.add('New PR on $exName: +${(exMaxWeight - prevBest).toStringAsFixed(1)} kg!');
          } else if (exVolume > prevVol && prevVol > 0) {
            insights.add('$exName volume increased (+${(exVolume - prevVol).round()} kg).');
          }
        }
      }
    }

    final estCalories = calories ?? ((durationMin * (_activityType == 'strength' ? 5.5 : 7.0)).roundToDouble());
    final payload = <String, dynamic>{
      'activity_type': _activityType,
      'title': title,
      if (widget.planId != null) 'plan_id': widget.planId,
      'duration_seconds': (durationMin * 60).clamp(60, 86400),
      if (distKm != null && distKm > 0)
        'distance_meters': _activityType == 'swimming' ? distKm : distKm * 1000.0,
      if (laps != null && laps > 0) 'laps': laps,
      if (_sessionTypeCtrl.text.trim().isNotEmpty) 'session_type': _sessionTypeCtrl.text.trim(),
      'calories_kcal': estCalories,
      if (loggedSets.isNotEmpty) 'sets': loggedSets,
      if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
      'started_at': _sessionStartedAt.toUtc().toIso8601String(),
      'client_ref': 'act-${DateTime.now().microsecondsSinceEpoch}',
    };

    try {
      final syncedOnline = await ref.read(personalFitnessProvider.notifier).logActivity(payload);
      await ref.read(sharedPreferencesProvider)?.remove(_draftKey);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title.trim().isEmpty ? 'Workout saved' : '${title.trim()} complete'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Duration: $durationMin min'),
              if (_activityType == 'strength') ...[
                Text('Sets completed: $totalCompletedSets • Total reps: $totalReps'),
                // Heaviest weight lifted, not reps × kg summed (users found "600 kg" confusing).
                if (topWeight > 0) Text('Top weight: ${topWeight % 1 == 0 ? topWeight.round() : topWeight} kg'),
              ],
              Text('Est. calories burned: ${estCalories.round()} kcal'),
              if (insights.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('Progressive Overload', style: AppTypography.labelLarge.copyWith(color: context.palette.primaryDark)),
                for (final line in insights) Text('• $line', style: AppTypography.bodySmall),
              ],
              const SizedBox(height: 8),
              Text(
                syncedOnline ? 'Synced to your permanent workout history.' : 'Saved offline — will sync automatically.',
                style: AppTypography.caption,
              ),
            ],
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save activity: $e')));
    }
  }

  String _nextSetType(String current) {
    return switch (current) {
      'working' => 'warmup',
      'warmup' => 'dropset',
      'dropset' => 'failure',
      _ => 'working',
    };
  }

  String _setTypeBadge(String type) {
    return switch (type) {
      'warmup' => 'WU',
      'dropset' => 'D',
      'failure' => 'F',
      _ => 'W',
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final needsDistance = _activityType == 'running' || _activityType == 'walking' || _activityType == 'cycling' || _activityType == 'swimming';
    final needsSessionType = _activityType == 'yoga' || _activityType == 'hiit' || _activityType == 'sports' || _activityType == 'custom';

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        elevation: 0,
        title: const Text('Log Workout'),
        actions: [
          if (_restRemaining > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ActionChip(
                  avatar: const Icon(LucideIcons.timer, size: 14),
                  label: Text('${_restRemaining}s'),
                  onPressed: () => _startRestTimer(_restRemaining + 15),
                ),
                IconButton(
                  tooltip: 'Skip rest',
                  icon: const Icon(LucideIcons.x, size: 16),
                  onPressed: () => _startRestTimer(0),
                ),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.pageHorizontalPadding),
        children: [
          Text('Activity Type', style: AppTypography.labelLarge.copyWith(color: p.textPrimary)),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _types.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final (key, label, icon) = _types[idx];
                final selected = _activityType == key;
                return ChoiceChip(
                  avatar: Icon(icon, size: 15),
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) => setState(() {
                    _activityType = key;
                    if (widget.initialTitle == null) {
                      _titleCtrl.text = _defaultTitleFor(key);
                    }
                    if (key == 'strength' && _exercises.isEmpty) {
                      _exercises.add(_StrengthExerciseEntry(initialName: 'Push-Up'));
                    }
                  }),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          RepsiTextField(label: 'Session Title', controller: _titleCtrl),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: RepsiTextField(
                  label: 'Duration (min)',
                  controller: _durationMinCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: RepsiTextField(
                  label: 'Calories (optional)',
                  hintText: 'Auto-estimated',
                  controller: _caloriesCtrl,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          if (needsDistance) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: RepsiTextField(
                    label: _activityType == 'swimming' ? 'Distance (meters)' : 'Distance (km)',
                    hintText: _activityType == 'swimming' ? '1000' : '5.0',
                    controller: _distanceKmCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                if (_activityType == 'swimming') ...[
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: RepsiTextField(
                      label: 'Laps',
                      hintText: '40',
                      controller: _lapsCtrl,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ],
            ),
          ],
          if (needsSessionType) ...[
            const SizedBox(height: AppSpacing.md),
            RepsiTextField(
              label: _activityType == 'yoga' ? 'Yoga Style' : 'Session Focus / Sport',
              hintText: _activityType == 'yoga' ? 'Vinyasa, Hatha, Mobility' : 'Intervals, Badminton, Conditioning',
              controller: _sessionTypeCtrl,
            ),
          ],
          if (_activityType == 'strength') ...[
            const SizedBox(height: AppSpacing.xl),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text('Exercises & Sets', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
                TextButton.icon(
                  onPressed: () => _startRestTimer(90),
                  icon: const Icon(LucideIcons.timer, size: 15),
                  label: const Text('90s Rest'),
                ),
                TextButton.icon(
                  onPressed: () => setState(() => _exercises.add(_StrengthExerciseEntry(initialName: ''))),
                  icon: const Icon(LucideIcons.plus, size: 15),
                  label: const Text('Add Exercise'),
                ),
              ],
            ),
            for (var exIdx = 0; exIdx < _exercises.length; exIdx++) ...[
              const SizedBox(height: AppSpacing.sm),
              RepsiCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: RepsiTextField(
                            label: 'Exercise ${exIdx + 1}',
                            hintText: 'e.g. Bench Press',
                            controller: _exercises[exIdx].nameCtrl,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Previous session lookup',
                          onPressed: () => _loadPrevious(
                            _exercises[exIdx],
                            _exercises[exIdx].exerciseId ?? _exercises[exIdx].nameCtrl.text,
                          ),
                          icon: const Icon(LucideIcons.history, size: 18),
                        ),
                        if (_exercises.length > 1)
                          IconButton(
                            tooltip: 'Remove exercise',
                            onPressed: () => setState(() {
                              _exercises[exIdx].dispose();
                              _exercises.removeAt(exIdx);
                            }),
                            icon: Icon(LucideIcons.trash2, size: 16, color: p.textMuted),
                          ),
                      ],
                    ),
                    if (_exercises[exIdx].previous != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: p.primarySoft,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                        ),
                        child: Text(
                          'Prev (${_exercises[exIdx].previous!['performed_on']}): '
                          '${_exercises[exIdx].previous!['best_weight_kg']} kg × '
                          '${_exercises[exIdx].previous!['best_reps']} reps',
                          style: AppTypography.caption.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    for (var setIdx = 0; setIdx < _exercises[exIdx].sets.length; setIdx++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            InkWell(
                              onTap: () => setState(() {
                                _exercises[exIdx].sets[setIdx].setType = _nextSetType(_exercises[exIdx].sets[setIdx].setType);
                              }),
                              borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                              child: Container(
                                width: 34,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _exercises[exIdx].sets[setIdx].setType == 'warmup'
                                      ? AppColors.warningSoft
                                      : p.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                                ),
                                child: Text(
                                  '${setIdx + 1}${_setTypeBadge(_exercises[exIdx].sets[setIdx].setType)}',
                                  style: AppTypography.caption.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _exercises[exIdx].sets[setIdx].weight,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'kg',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _exercises[exIdx].sets[setIdx].reps,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Reps',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  final cur = _exercises[exIdx].sets[setIdx];
                                  cur.completed = !cur.completed;
                                  if (cur.completed) _startRestTimer(60);
                                });
                              },
                              icon: Icon(
                                _exercises[exIdx].sets[setIdx].completed
                                    ? LucideIcons.circleCheck
                                    : LucideIcons.circle,
                                color: _exercises[exIdx].sets[setIdx].completed ? AppColors.success : p.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            final last = _exercises[exIdx].sets.lastOrNull;
                            _exercises[exIdx].sets.add(_SetEntry(
                              repsText: last?.reps.text ?? '10',
                              weightText: last?.weight.text ?? '20',
                            ));
                          });
                        },
                        icon: const Icon(LucideIcons.plus, size: 15),
                        label: const Text('Add Set (Tap badge: W / WU / D / F)'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.md),
          RepsiTextField(
            label: 'Notes (Optional)',
            hintText: 'How did the session feel?',
            controller: _notesCtrl,
          ),
          const SizedBox(height: AppSpacing.xxl),
          RepsiButton(
            text: 'Finish & Save Workout',
            isFullWidth: true,
            size: RepsiButtonSize.large,
            isLoading: _saving,
            onPressed: _saving ? null : _save,
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}
