import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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

  // A set starts empty and unticked: it only counts once the person ticks it.
  _SetEntry({
    String repsText = '',
    String weightText = '',
    this.setType = 'working',
    this.completed = false,
  })  : reps = TextEditingController(text: repsText),
        weight = TextEditingController(text: weightText);

  void dispose() {
    reps.dispose();
    weight.dispose();
  }
}

String _kg(num w) => w == w.roundToDouble() ? '${w.round()}' : '$w';

class _StrengthExerciseEntry {
  final String? exerciseId;
  final TextEditingController nameCtrl;
  final List<_SetEntry> sets;
  Map<String, dynamic>? previous;
  String? previousFor; // the exercise [previous] was looked up for
  final bool fromPlan;

  _StrengthExerciseEntry({
    this.exerciseId,
    required String initialName,
    List<_SetEntry>? initialSets,
    this.fromPlan = false,
  })  : nameCtrl = TextEditingController(text: initialName),
        sets = initialSets ?? [_SetEntry(), _SetEntry(), _SetEntry()];

  /// Fills untouched sets with last time's weights and reps. Anything typed or ticked is left alone.
  void fillFromPrevious() {
    final last = (previous?['sets'] as List? ?? const []).whereType<Map>().toList();
    if (last.isEmpty || sets.any((s) => s.completed)) return;
    final untouched = sets.every((s) => s.reps.text.isEmpty && s.weight.text.isEmpty);
    if (!fromPlan && untouched) {
      while (sets.length < last.length && sets.length < 10) {
        sets.add(_SetEntry());
      }
    }
    for (var i = 0; i < sets.length; i++) {
      final from = last[i < last.length ? i : last.length - 1];
      final s = sets[i];
      if (s.weight.text.isEmpty) {
        final w = (from['weight_kg'] as num?)?.toDouble() ?? 0;
        if (w > 0) s.weight.text = _kg(w);
      }
      if (s.reps.text.isEmpty) {
        final r = (from['reps'] as num?)?.toInt() ?? 0;
        if (r > 0) s.reps.text = '$r';
      }
      if (untouched && i < last.length) s.setType = from['set_type']?.toString() ?? s.setType;
    }
  }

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
  Timer? _nameTimer;
  final DateTime _sessionStartedAt = DateTime.now();
  late DateTime _day = DateUtils.dateOnly(_sessionStartedAt);

  @override
  void initState() {
    super.initState();
    _activityType = widget.initialActivityType;
    _titleCtrl = TextEditingController(text: widget.initialTitle ?? _defaultTitleFor(_activityType));
    if (widget.initialExercises != null && widget.initialExercises!.isNotEmpty) {
      for (final ex in widget.initialExercises!) {
        final name = ex['name']?.toString() ?? 'Exercise';
        final targetSets = (ex['sets'] as num?)?.toInt() ?? 3;
        final target = ex['target_weight_kg'] as num?;
        // "8-12" starts at 8; "AMRAP" leaves the field for the person to fill.
        final reps = RegExp(r'\d+').firstMatch(ex['reps']?.toString() ?? '')?.group(0) ?? '';
        final entry = _StrengthExerciseEntry(
          exerciseId: ex['exercise_id']?.toString(),
          initialName: name,
          fromPlan: true,
          initialSets: List.generate(
              targetSets.clamp(1, 10), (_) => _SetEntry(weightText: target == null || target <= 0 ? '' : _kg(target), repsText: reps)),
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
                  repsText: s['reps']?.toString() ?? '',
                  weightText: s['weight']?.toString() ?? '',
                  setType: s['set_type']?.toString() ?? 'working',
                  completed: s['completed'] == true,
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
    if (key.trim().length < 3) return;
    entry.previousFor = key;
    final prev = await ref.read(personalRepositoryProvider).fetchPreviousExercise(key.trim());
    // Gone, or renamed while we were asking.
    if (!mounted || entry.previousFor != key || !_exercises.contains(entry)) return;
    setState(() {
      entry.previous = prev != null && prev['found'] == true ? prev : null;
      entry.fillFromPrevious();
    });
  }

  /// Looks the exercise up a moment after its name stops changing.
  void _onNameChanged(_StrengthExerciseEntry entry, String name) {
    _nameTimer?.cancel();
    _nameTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) _loadPrevious(entry, name);
    });
  }

  void _toggleSet(_SetEntry set) {
    if (!set.completed && (int.tryParse(set.reps.text.trim()) ?? 0) <= 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Enter the reps first, then tick the set.')));
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => set.completed = !set.completed);
    if (set.completed) _startRestTimer(60);
  }

  static String _lastTime(Map<String, dynamic> prev) {
    final day = DateTime.tryParse(prev['performed_on']?.toString() ?? '');
    final sets = [
      for (final s in (prev['sets'] as List? ?? const []).whereType<Map>())
        if ((s['weight_kg'] as num? ?? 0) > 0) '${_kg(s['weight_kg'] as num)} kg × ${s['reps']}' else '${s['reps']} reps',
    ];
    return 'Last time${day == null ? '' : ' (${DateFormat('d MMM').format(day)})'}: ${sets.take(5).join(', ')}';
  }

  /// Nothing ticked: either everything was done and they forgot, or it's too early to save.
  Future<bool> _confirmNothingTicked() async {
    final all = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('No sets ticked'),
        content: const Text('Only ticked sets are saved. Did you do all of them?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Go back')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, tick all')),
        ],
      ),
    );
    if (all != true || !mounted) return false;
    setState(() {
      for (final s in _exercises.expand((e) => e.sets)) {
        if ((int.tryParse(s.reps.text.trim()) ?? 0) > 0) s.completed = true;
      }
    });
    return true;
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
    _nameTimer?.cancel();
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
    if (_activityType == 'strength') {
      final sets = _exercises.expand((e) => e.sets);
      final anyFilled = sets.any((s) => (int.tryParse(s.reps.text.trim()) ?? 0) > 0);
      if (anyFilled && !sets.any((s) => s.completed) && !await _confirmNothingTicked()) return;
    }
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
          if (!s.completed) continue; // not done, so not part of the workout
          final r = int.tryParse(s.reps.text.trim()) ?? 0;
          final w = double.tryParse(s.weight.text.trim()) ?? 0.0;
          totalCompletedSets++;
          totalReps += r;
          if (s.setType != 'warmup') {
            exVolume += r * w;
            if (w > exMaxWeight) exMaxWeight = w;
            if (w > topWeight) topWeight = w;
          }
          loggedSets.add({
            if (ex.exerciseId != null) 'exercise_id': ex.exerciseId,
            'exercise_name': exName,
            'set_number': i + 1,
            'set_type': s.setType,
            'reps': r,
            'weight_kg': w,
            'completed': true,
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
      // An older day is saved at 6 in the evening; the time of day isn't known.
      'started_at': (DateUtils.isSameDay(_day, _sessionStartedAt) ? _sessionStartedAt : DateTime(_day.year, _day.month, _day.day, 18)).toUtc().toIso8601String(),
      'performed_on': DateFormat('yyyy-MM-dd').format(_day),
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
                Text('Better than last time', style: AppTypography.labelLarge.copyWith(color: context.palette.primaryDark)),
                for (final line in insights) Text('• $line', style: AppTypography.bodySmall),
              ],
              const SizedBox(height: 8),
              Text(
                syncedOnline ? 'Saved to your history.' : 'Saved on this phone. It uploads when you are back online.',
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save it: $e')));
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
        title: const Text('Add a workout'),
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
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.calendar, size: 20, color: AppColors.primary),
            title: Text(DateUtils.isSameDay(_day, DateTime.now()) ? 'Today' : DateFormat.MMMEd().format(_day),
                style: AppTypography.labelLarge.copyWith(color: p.textPrimary)),
            subtitle: const Text('When did you train?'),
            trailing: const Text('Change'),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(now.year - 2), lastDate: now);
              if (picked != null && mounted) setState(() => _day = picked);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('What did you do?', style: AppTypography.labelLarge.copyWith(color: p.textPrimary)),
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
          RepsiTextField(label: 'Name', controller: _titleCtrl),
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
              label: _activityType == 'yoga' ? 'Yoga Style' : 'Which sport or class?',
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
                Text('Exercises', style: AppTypography.headingSmall.copyWith(color: p.textPrimary)),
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
                            onChanged: (v) => _onNameChanged(_exercises[exIdx], v),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Show last time',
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
                          _lastTime(_exercises[exIdx].previous!),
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
                              tooltip: _exercises[exIdx].sets[setIdx].completed ? 'Set done' : 'Tick set ${setIdx + 1} as done',
                              onPressed: () => _toggleSet(_exercises[exIdx].sets[setIdx]),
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
                              repsText: last?.reps.text ?? '',
                              weightText: last?.weight.text ?? '',
                            ));
                          });
                        },
                        icon: const Icon(LucideIcons.plus, size: 15),
                        label: const Text('Add set'),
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
            hintText: 'How did it feel?',
            controller: _notesCtrl,
          ),
          const SizedBox(height: AppSpacing.xxl),
          RepsiButton(
            text: 'Save workout',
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
