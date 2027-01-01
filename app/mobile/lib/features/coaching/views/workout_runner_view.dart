import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/animations/repsi_motion.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../coaching_labels.dart';
import '../data/coaching_models.dart';
import '../providers/workout_day_status_provider.dart';
import '../../ai/widgets/ai_age.dart';
import '../../ai/widgets/ai_report.dart';
import '../../workouts/exercise_demo.dart';
import '../../workouts/home_workouts.dart';
import '../../workouts/routines_data.dart' show strengthHistoryProvider;
import '../../member/presentation/exercise_media_widget.dart';
import '../../personal/data/personal_repository.dart';
import '../../personal/providers/personal_provider.dart';
import 'workout_plan_view.dart' show showExerciseSheet;

enum _Phase { work, rest, done }

/// Guided session for one workout day: tracks sets/reps/weights with previous-session lookup,
/// supports exercise substitution, runs rest countdowns, and saves offline-first when completed.
class WorkoutRunnerView extends ConsumerStatefulWidget {
  final PlannedDay day;
  /// The person's own workout day this came from, so the calendar ticks it off.
  final String? planId;
  const WorkoutRunnerView({super.key, required this.day, this.planId});

  @override
  ConsumerState<WorkoutRunnerView> createState() => _WorkoutRunnerViewState();
}

class _WorkoutRunnerViewState extends ConsumerState<WorkoutRunnerView> {
  Timer? _ticker;
  int _exercise = 0;
  int _set = 1;
  _Phase _phase = _Phase.work;
  int _elapsed = 0;
  int _remaining = 0; // countdown for timed work or rest
  int _countdownTotal = 1;
  bool _running = false; // countdown running
  int _setsDone = 0;

  late List<PlannedExercise> _mutableExercises;
  final Map<String, Map<String, dynamic>> _previousByExercise = {};
  final List<Map<String, dynamic>> _loggedSets = [];
  final _weightCtrl = TextEditingController();
  final _repsCtrl = TextEditingController();
  bool _savedSession = false;

  List<PlannedExercise> get _exercises => _mutableExercises;
  PlannedExercise get _current => _exercises[_exercise];
  int get _totalSets => _exercises.fold(0, (sum, e) => sum + e.sets);

  @override
  void initState() {
    super.initState();
    _mutableExercises = List<PlannedExercise>.from(widget.day.exercises);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _enterExercise();
    _prepareWork();
  }

  static bool _needsWeight(PlannedExercise e) =>
      !e.isTimed && (e.targetWeightKg != null || !(e.equipment.length == 1 && e.equipment.first == 'bodyweight') && !usesNoWeight(e.name));

  static String _kg(num v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

  /// Fills in this exercise's own target, then last time's numbers once they arrive.
  void _enterExercise() {
    final e = _current;
    _repsCtrl.text = RegExp(r'\d+').firstMatch(e.reps ?? '')?.group(0) ?? '';
    _weightCtrl.text = e.targetWeightKg == null ? '' : _kg(e.targetWeightKg!);
    Future.microtask(() => _loadPreviousFor(e));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPreviousFor(PlannedExercise ex) async {
    final key = ex.exerciseId.isNotEmpty ? ex.exerciseId : ex.name;
    final reps = _repsCtrl.text, weight = _weightCtrl.text;
    final prev = _previousByExercise[key] ?? await ref.read(personalRepositoryProvider).fetchPreviousExercise(key);
    if (!mounted || prev == null || prev['found'] != true) return;
    setState(() {
      _previousByExercise[key] = prev;
      // Too late if the person has moved on or typed something themself.
      if (!identical(_current, ex) || _repsCtrl.text != reps || _weightCtrl.text != weight) return;
      final bw = (prev['best_weight_kg'] as num?)?.toDouble();
      final br = (prev['best_reps'] as num?)?.toInt();
      if (bw != null && bw > 0) _weightCtrl.text = _kg(bw);
      if (br != null && br > 0) _repsCtrl.text = '$br';
    });
  }

  Future<void> _suggestSubstitution() async {
    final ex = _current;
    await askAiAge(context, ref); // without AI the server suggests swaps from the exercise library
    if (!mounted) return;
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.post(ApiEndpoints.aiCoachAsk, data: {
        'mode': 'substitution',
        'exercise_name': ex.name,
      });
      final data = Map<String, dynamic>.from(res.data as Map);
      final alts = List<String>.from(data['alternatives'] as List? ?? const []);
      if (!mounted || alts.isEmpty) return;
      final picked = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Substitute for ${ex.name}', style: AppTypography.headingSmall),
              ),
              for (final alt in alts)
                ListTile(
                  leading: const Icon(Icons.swap_horiz_rounded),
                  title: Text(alt),
                  onTap: () => Navigator.pop(ctx, alt),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: AiReportButton(
                  feature: 'coach',
                  answer: ['Substitute for ${ex.name}', for (final alt in alts) '- $alt'].join('\n'),
                ),
              ),
            ],
          ),
        ),
      );
      if (picked != null && mounted) {
        setState(() {
          _mutableExercises[_exercise] = PlannedExercise(
            exerciseId: picked,
            name: picked,
            category: ex.category,
            sets: ex.sets,
            reps: ex.reps,
            durationSeconds: ex.durationSeconds,
            restSeconds: ex.restSeconds,
            primaryMuscles: ex.primaryMuscles,
            equipment: ex.equipment,
            instructions: ex.instructions,
            description: 'Substituted for ${ex.name}',
          );
          _enterExercise();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not fetch substitutions right now.')),
        );
      }
    }
  }

  void _tick() {
    if (!mounted || _phase == _Phase.done) return;
    setState(() {
      _elapsed++;
      if (_running && _remaining > 0) {
        _remaining--;
        if (_remaining <= 3 && _remaining > 0) HapticFeedback.selectionClick();
        if (_remaining == 0) {
          _running = false;
          HapticFeedback.heavyImpact();
          if (_phase == _Phase.rest) {
            _prepareWork();
          } else {
            _completeSet();
          }
        }
      }
    });
  }

  void _prepareWork() {
    _phase = _Phase.work;
    if (_current.isTimed) {
      _remaining = _current.durationSeconds!;
      _countdownTotal = _remaining;
    }
    _running = false;
  }

  String get _dayKey => workoutDayKey(widget.day.index, widget.day.focus, widget.day.name);

  String _title(AppLocalizations l) {
    final name = widget.day.name?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final focus = dayFocusLabel(l, widget.day.focus);
    return focus.isEmpty ? 'Workout' : focus;
  }

  /// Saves the sets done so far, once. Works offline; the person is told if it could not be kept.
  void _saveWorkout() {
    if (_savedSession || _loggedSets.isEmpty) return;
    _savedSession = true;
    final title = _title(context.l10n);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ended = DateTime.now();
    final payload = {
      'activity_type': 'strength',
      'title': title,
      if (widget.planId != null) 'plan_id': widget.planId,
      'duration_seconds': math.max(1, _elapsed),
      'sets': _loggedSets,
      'started_at': ended.subtract(Duration(seconds: _elapsed)).toUtc().toIso8601String(),
      'completed_at': ended.toUtc().toIso8601String(),
      'client_ref': 'runner-${ended.microsecondsSinceEpoch}',
    };
    Future.microtask(() async {
      try {
        await container.read(personalFitnessProvider.notifier).logActivity(payload);
        container.invalidate(strengthHistoryProvider);
      } catch (_) {
        messenger?.showSnackBar(const SnackBar(content: Text('Your workout could not be saved. Please add it from Workouts.')));
      }
    });
  }

  void _completeSet() {
    _setsDone++;
    if (_setsDone == 1) {
      Future.microtask(() => ref.read(workoutDayStatusProvider.notifier).mark(_dayKey, WorkoutDayStatus.inProgress));
    }
    final ex = _current;
    _loggedSets.add({
      'exercise_id': ex.exerciseId,
      'exercise_name': ex.name,
      'set_number': _set,
      'reps': ex.isTimed ? 0 : (int.tryParse(_repsCtrl.text.trim()) ?? 0),
      'weight_kg': _needsWeight(ex) ? (double.tryParse(_weightCtrl.text.trim().replaceAll(',', '.')) ?? 0.0) : 0.0,
      if (ex.isTimed) 'duration_seconds': ex.durationSeconds,
      'completed': true,
    });
    final lastSet = _set >= _current.sets;
    final lastExercise = _exercise >= _exercises.length - 1;
    if (lastSet && lastExercise) {
      _phase = _Phase.done;
      HapticFeedback.heavyImpact();
      if (!_savedSession) {
        Future.microtask(() => ref.read(workoutDayStatusProvider.notifier).mark(_dayKey, WorkoutDayStatus.completed));
        _saveWorkout();
      }
      return;
    }
    if (lastSet) {
      _exercise++;
      _set = 1;
      _enterExercise();
    } else {
      _set++;
    }
    final rest = _exercises[lastSet ? _exercise - 1 : _exercise].restSeconds;
    _phase = _Phase.rest;
    _remaining = rest;
    _countdownTotal = math.max(1, rest);
    _running = true;
  }

  void _skipRest() => setState(_prepareWork);

  void _addRest() => setState(() {
        _remaining += 15;
        _countdownTotal += 15;
      });

  void _onPrimary() {
    HapticFeedback.mediumImpact();
    setState(() {
      if (_phase == _Phase.work && _current.isTimed && !_running && _remaining > 0) {
        _running = true;
      } else if (_phase == _Phase.work && _current.isTimed && _running) {
        _running = false;
      } else if (_phase == _Phase.work) {
        _completeSet();
      }
    });
  }

  Future<bool> _confirmLeave() async {
    if (_phase == _Phase.done || _setsDone == 0) return true;
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.endWorkoutTitle),
        content: Text(l.endWorkoutBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.keepGoing)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.endWorkout)),
        ],
      ),
    );
    if (ok == true && mounted) _saveWorkout();
    return ok == true;
  }

  String _clock(int seconds) {
    final m = seconds ~/ 60, s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.done) {
      return _WorkoutDone(day: widget.day, title: _title(context.l10n), seconds: _elapsed, sets: _setsDone);
    }
    final l = context.l10n;
    final palette = context.palette;
    final e = _current;
    final isRest = _phase == _Phase.rest;
    // Big enough to read the movement, small enough to keep the set controls on screen.
    final demoHeight = (MediaQuery.sizeOf(context).height * 0.28).clamp(170.0, 280.0);
    final next = _set < e.sets
        ? null
        : (_exercise + 1 < _exercises.length ? _exercises[_exercise + 1] : null);

    final String primaryLabel;
    if (e.isTimed && !isRest) {
      primaryLabel = _running ? l.pause : (_remaining == _countdownTotal ? l.startSet : l.resume);
    } else {
      primaryLabel = l.setDone;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          backgroundColor: palette.background,
          leading: IconButton(
            tooltip: l.commonClose,
            icon: const Icon(Icons.close_rounded),
            onPressed: () async {
              if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
            },
          ),
          title: Text(_title(l)),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Row(children: [
                  Icon(Icons.timer_outlined, size: 18, color: palette.textSecondary),
                  const SizedBox(width: 4),
                  Text(_clock(_elapsed),
                      style: AppTypography.bodySmall.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()], fontWeight: FontWeight.w700, color: palette.text)),
                ]),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageHorizontalPadding),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: _setsDone / math.max(1, _totalSets)),
                duration: RepsiMotion.card,
                builder: (_, v, __) => ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 6,
                    backgroundColor: palette.surfaceSecondary,
                    valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            final ring = math.min(c.maxWidth * 0.62, c.maxHeight * 0.38).clamp(160.0, 280.0);
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageHorizontalPadding, vertical: 16),
                    child: AnimatedSwitcher(
                      duration: RepsiMotion.card,
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(a), child: child),
                      ),
                      child: Column(
                        key: ValueKey('$_exercise-$_set-${_phase.name}'),
                        children: [
                          Text(
                            isRest ? l.restTime.toUpperCase() : l.exerciseOfTotal(_exercise + 1, _exercises.length).toUpperCase(),
                            style: AppTypography.caption.copyWith(
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w800,
                                color: isRest ? AppColors.accentTeal : AppColors.primary),
                          ),
                          const SizedBox(height: 8),
                          Text(isRest ? l.nextUpName(e.name) : e.name,
                              textAlign: TextAlign.center,
                              style: AppTypography.heading.copyWith(fontSize: 26, fontWeight: FontWeight.w800, color: palette.text)),
                          const SizedBox(height: 6),
                          if (!isRest)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (e.isSuperset) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                                    ),
                                    child: Text(
                                      '⚡ SUPERSET ${e.groupLabel}',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.amber),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Text(l.setOfTotal(_set, e.sets),
                                    style: AppTypography.bodySecondary.copyWith(color: palette.textSecondary, fontWeight: FontWeight.w600)),
                                if (e.targetWeightKg != null) ...[
                                  const SizedBox(width: 8),
                                  Text('· ${e.targetWeightKg} kg',
                                      style: AppTypography.bodySecondary.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w700)),
                                ],
                              ],
                            ),
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                            child: SizedBox(
                              height: demoHeight,
                              width: double.infinity,
                              child: e.mediaUrl == null && guideFor(e.name) != null
                                  ? Container(
                                      // The same full-width frame as the other demonstrations.
                                      clipBehavior: Clip.antiAlias,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: palette.surface,
                                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                                        border: Border.all(color: palette.border),
                                      ),
                                      child: ExerciseDemo(name: e.name, size: demoHeight - 2),
                                    )
                                  : ExerciseDemonstrationMedia(
                                mediaUrl: e.mediaUrl,
                                exerciseName: e.name,
                                height: demoHeight,
                                width: double.infinity,
                                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                                showControls: true,
                                showBadge: true,
                                badgeText: isRest ? 'Next' : 'How to do it',
                              ),
                            ),
                          ),
                          if (!isRest && e.notes != null && e.notes!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                                border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.flash_on_rounded, size: 14, color: AppColors.primary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      e.notes!,
                                      style: TextStyle(fontSize: 12, color: palette.text, height: 1.3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          if (!isRest) ...[
                            Builder(builder: (_) {
                              final prev = _previousByExercise[e.exerciseId.isNotEmpty ? e.exerciseId : e.name];
                              if (e.isTimed || prev == null || prev['found'] != true || (prev['best_reps'] as num? ?? 0) <= 0) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text(
                                  'Last time: ${_needsWeight(e) && (prev['best_weight_kg'] as num? ?? 0) > 0 ? '${_kg(prev['best_weight_kg'] as num)} kg × ' : ''}${prev['best_reps']} reps',
                                  style: AppTypography.caption.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w700),
                                ),
                              );
                            }),
                            if (!e.isTimed) ...[
                              Row(
                                children: [
                                  if (_needsWeight(e)) ...[
                                  Expanded(
                                    child: TextField(
                                      controller: _weightCtrl,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: const InputDecoration(
                                        labelText: 'Weight (kg)',
                                        isDense: true,
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    child: TextField(
                                      controller: _repsCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Reps',
                                        isDense: true,
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Swap Exercise',
                                    onPressed: _suggestSubstitution,
                                    icon: const Icon(Icons.swap_horiz_rounded, color: AppColors.primary),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                            ],
                          ],
                          SizedBox.square(
                            dimension: ring,
                            child: _ProgressRing(
                              progress: (isRest || e.isTimed) ? _remaining / math.max(1, _countdownTotal) : 1,
                              color: isRest ? AppColors.accentTeal : AppColors.primary,
                              track: palette.surfaceSecondary,
                              pulsing: !isRest && !e.isTimed,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FittedBox(
                                    child: Text(
                                      (isRest || e.isTimed) ? _clock(_remaining) : (e.reps ?? ''),
                                      style: AppTypography.heading.copyWith(
                                          fontSize: 48,
                                          fontWeight: FontWeight.w900,
                                          color: palette.text,
                                          fontFeatures: const [FontFeature.tabularFigures()]),
                                    ),
                                  ),
                                  Text(
                                    isRest ? l.restTime : (e.isTimed ? l.holdOrMove : l.repsLabel),
                                    style: AppTypography.caption.copyWith(color: palette.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          if (!isRest)
                            TextButton.icon(
                              onPressed: () => e.instructions.isEmpty && guideFor(e.name) != null ? showExerciseGuide(context, e.name) : showExerciseSheet(context, e),
                              icon: const Icon(Icons.menu_book_rounded, size: 18),
                              label: Text(l.howToDoIt),
                            ),
                          if (isRest)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                                  onPressed: _addRest,
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: Text(l.plusSeconds(15)),
                                ),
                              ],
                            ),
                          if (next != null && !isRest) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                                border: palette.cardBorder,
                              ),
                              child: Row(children: [
                                Icon(Icons.skip_next_rounded, color: palette.textMuted),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(l.nextUpName(next.name),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodySmall.copyWith(color: palette.textSecondary)),
                                ),
                              ]),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 8, AppSpacing.pageHorizontalPadding, 16),
                  child: isRest
                      ? RepsiButton(
                          text: l.skipRest,
                          isFullWidth: true,
                          variant: RepsiButtonVariant.outline,
                          trailingIcon: const Icon(Icons.fast_forward_rounded, size: 18),
                          onPressed: _skipRest,
                        )
                      : RepsiButton(
                          text: primaryLabel,
                          isFullWidth: true,
                          leadingIcon: Icon(
                              e.isTimed ? (_running ? Icons.pause_rounded : Icons.play_arrow_rounded) : Icons.check_rounded,
                              size: 20),
                          onPressed: _onPrimary,
                        ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _ProgressRing extends StatefulWidget {
  final double progress;
  final Color color;
  final Color track;
  final bool pulsing;
  final Widget child;
  const _ProgressRing(
      {required this.progress, required this.color, required this.track, required this.pulsing, required this.child});

  @override
  State<_ProgressRing> createState() => _ProgressRingState();
}

class _ProgressRingState extends State<_ProgressRing> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    if (widget.pulsing) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _ProgressRing old) {
    super.didUpdateWidget(old);
    if (widget.pulsing && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.pulsing && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final glow = reduceMotion ? 0.0 : _pulse.value;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: widget.progress.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 900),
          curve: Curves.linear,
          builder: (_, value, __) => CustomPaint(
            painter: _RingPainter(value: value, color: widget.color, track: widget.track, glow: glow),
            child: Center(child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;
  final Color track;
  final double glow;
  _RingPainter({required this.value, required this.color, required this.track, required this.glow});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.07;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2 + 6);
    if (glow > 0) {
      canvas.drawCircle(rect.center, arcRect.width / 2,
          Paint()
            ..color = color.withValues(alpha: 0.10 + 0.12 * glow)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 + 12 * glow));
    }
    canvas.drawArc(arcRect, 0, math.pi * 2, false,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
    canvas.drawArc(arcRect, -math.pi / 2, math.pi * 2 * value, false,
        Paint()
          ..shader = SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: math.pi * 1.5,
            colors: [color.withValues(alpha: 0.6), color],
          ).createShader(arcRect)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value || old.color != color || old.glow != glow || old.track != track;
}

class _WorkoutDone extends StatefulWidget {
  final PlannedDay day;
  final String title;
  final int seconds;
  final int sets;
  const _WorkoutDone({required this.day, required this.title, required this.seconds, required this.sets});

  @override
  State<_WorkoutDone> createState() => _WorkoutDoneState();
}

class _WorkoutDoneState extends State<_WorkoutDone> with SingleTickerProviderStateMixin {
  late final AnimationController _burst =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final minutes = math.max(1, (widget.seconds / 60).round());
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              SizedBox(
                width: 220,
                height: 220,
                child: AnimatedBuilder(
                  animation: _burst,
                  builder: (_, child) => CustomPaint(
                    painter: _BurstPainter(_burst.value),
                    child: Center(
                      child: Transform.scale(
                        scale: Curves.elasticOut.transform(_burst.value.clamp(0.0, 1.0)),
                        child: child,
                      ),
                    ),
                  ),
                  child: Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: AppColors.energyGradient),

                    ),
                    child: const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 52),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(l.workoutCompleteTitle,
                  textAlign: TextAlign.center,
                  style: AppTypography.heading.copyWith(color: AppColors.inkText, fontSize: 28, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text(l.workoutCompleteSubtitle(widget.title),
                  textAlign: TextAlign.center, style: AppTypography.bodySecondary.copyWith(color: AppColors.inkTextSecondary)),
              const SizedBox(height: 28),
              Row(children: [
                _DoneStat(value: l.unitMinutes(minutes), label: l.statDuration),
                const SizedBox(width: 10),
                _DoneStat(value: '${widget.day.exercises.length}', label: l.statExercises),
                const SizedBox(width: 10),
                _DoneStat(value: '${widget.sets}', label: l.statSets),
              ]),
              const Spacer(),
              RepsiButton(text: l.commonDone, isFullWidth: true, onPressed: () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    );
  }
}

class _DoneStat extends StatelessWidget {
  final String value;
  final String label;
  const _DoneStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: AppColors.inkSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.inkBorder),
          ),
          child: Column(children: [
            FittedBox(
              child: Text(value,
                  style: AppTypography.heading.copyWith(color: AppColors.inkText, fontSize: 20, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: AppColors.inkTextSecondary)),
          ]),
        ),
      );
}

class _BurstPainter extends CustomPainter {
  final double t;
  _BurstPainter(this.t);

  static const _colors = [
    AppColors.primaryBright, AppColors.accentAmber, AppColors.accentPink, AppColors.accentTeal, AppColors.accentViolet,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0);
    for (var i = 0; i < 18; i++) {
      final angle = (math.pi * 2 / 18) * i;
      final distance = 50 + 60 * eased + (i.isEven ? 10 : 0);
      final p = center + Offset(math.cos(angle), math.sin(angle)) * distance;
      canvas.drawCircle(p, i.isEven ? 4 : 3, Paint()..color = _colors[i % _colors.length].withValues(alpha: fade));
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.t != t;
}
