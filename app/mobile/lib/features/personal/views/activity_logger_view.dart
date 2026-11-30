import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../data/personal_repository.dart';
import '../providers/personal_provider.dart';

class _StrengthExerciseEntry {
  final String? exerciseId;
  final TextEditingController nameCtrl;
  final List<({TextEditingController reps, TextEditingController weight, bool completed})> sets;
  Map<String, dynamic>? previous;

  _StrengthExerciseEntry({
    this.exerciseId,
    required String initialName,
  })  : nameCtrl = TextEditingController(text: initialName),
        sets = [
          (reps: TextEditingController(text: '10'), weight: TextEditingController(text: '20'), completed: true),
          (reps: TextEditingController(text: '10'), weight: TextEditingController(text: '20'), completed: true),
          (reps: TextEditingController(text: '10'), weight: TextEditingController(text: '20'), completed: true),
        ];

  void dispose() {
    nameCtrl.dispose();
    for (final s in sets) {
      s.reps.dispose();
      s.weight.dispose();
    }
  }
}

/// Multi-activity & strength workout logger supporting offline-first queuing (`client_ref`),
/// previous-session comparisons for strength exercises, and an integrated rest timer.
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

  @override
  void initState() {
    super.initState();
    _activityType = widget.initialActivityType;
    _titleCtrl = TextEditingController(text: widget.initialTitle ?? _defaultTitleFor(_activityType));
    if (widget.initialExercises != null && widget.initialExercises!.isNotEmpty) {
      for (final ex in widget.initialExercises!) {
        final name = ex['name']?.toString() ?? 'Exercise';
        final entry = _StrengthExerciseEntry(
          exerciseId: ex['exercise_id']?.toString(),
          initialName: name,
        );
        _exercises.add(entry);
        _loadPrevious(entry, ex['exercise_id']?.toString() ?? name);
      }
    } else if (_activityType == 'strength') {
      _exercises.add(_StrengthExerciseEntry(initialName: 'Barbell Squat'));
      _loadPrevious(_exercises.first, 'Barbell Squat');
    }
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
    setState(() => _restRemaining = seconds);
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

    final durationMin = int.tryParse(_durationMinCtrl.text.trim()) ?? 30;
    final distKm = double.tryParse(_distanceKmCtrl.text.trim());
    final laps = int.tryParse(_lapsCtrl.text.trim());
    final calories = double.tryParse(_caloriesCtrl.text.trim());

    final loggedSets = <Map<String, dynamic>>[];
    if (_activityType == 'strength') {
      for (final ex in _exercises) {
        final exName = ex.nameCtrl.text.trim();
        if (exName.isEmpty) continue;
        for (var i = 0; i < ex.sets.length; i++) {
          final s = ex.sets[i];
          loggedSets.add({
            if (ex.exerciseId != null) 'exercise_id': ex.exerciseId,
            'exercise_name': exName,
            'set_number': i + 1,
            'reps': int.tryParse(s.reps.text.trim()) ?? 0,
            'weight_kg': double.tryParse(s.weight.text.trim()) ?? 0.0,
            'completed': s.completed,
          });
        }
      }
    }

    final payload = <String, dynamic>{
      'activity_type': _activityType,
      'title': title,
      if (widget.planId != null) 'plan_id': widget.planId,
      'duration_seconds': (durationMin * 60).clamp(60, 86400),
      if (distKm != null && distKm > 0)
        'distance_meters': _activityType == 'swimming' ? distKm : distKm * 1000.0,
      if (laps != null && laps > 0) 'laps': laps,
      if (_sessionTypeCtrl.text.trim().isNotEmpty) 'session_type': _sessionTypeCtrl.text.trim(),
      if (calories != null && calories > 0) 'calories_kcal': calories,
      if (loggedSets.isNotEmpty) 'sets': loggedSets,
      if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
      'started_at': DateTime.now().toUtc().toIso8601String(),
      'client_ref': 'act-${DateTime.now().microsecondsSinceEpoch}',
    };

    try {
      final syncedOnline = await ref.read(personalFitnessProvider.notifier).logActivity(payload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            syncedOnline
                ? '$title saved to your workout history.'
                : '$title saved offline and queued to sync automatically.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save activity: $e')));
    }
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
        title: const Text('Log Workout or Activity'),
        actions: [
          if (_restRemaining > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Chip(
                avatar: const Icon(LucideIcons.timer, size: 15),
                label: Text('Rest ${_restRemaining}s'),
              ),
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
                      _exercises.add(_StrengthExerciseEntry(initialName: 'Push-up'));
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
                  hintText: 'kcal',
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
                  onPressed: () => _startRestTimer(60),
                  icon: const Icon(LucideIcons.timer, size: 15),
                  label: const Text('60s Rest'),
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
                      ],
                    ),
                    if (_exercises[exIdx].previous != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: p.primarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Last session (${_exercises[exIdx].previous!['performed_on']}): '
                          'Best ${_exercises[exIdx].previous!['best_weight_kg']} kg × '
                          '${_exercises[exIdx].previous!['best_reps']} reps',
                          style: AppTypography.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    for (var setIdx = 0; setIdx < _exercises[exIdx].sets.length; setIdx++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 48,
                              child: Text('Set ${setIdx + 1}', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _exercises[exIdx].sets[setIdx].weight,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Weight (kg)',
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
                                  _exercises[exIdx].sets[setIdx] = (
                                    reps: cur.reps,
                                    weight: cur.weight,
                                    completed: !cur.completed,
                                  );
                                  if (!cur.completed) _startRestTimer(60);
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
                            _exercises[exIdx].sets.add((
                              reps: TextEditingController(text: last?.reps.text ?? '10'),
                              weight: TextEditingController(text: last?.weight.text ?? '20'),
                              completed: true,
                            ));
                          });
                        },
                        icon: const Icon(LucideIcons.plus, size: 15),
                        label: const Text('Add Set'),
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
            text: 'Complete & Save Workout',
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
