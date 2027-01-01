import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../personal/data/personal_repository.dart';
import '../../personal/providers/personal_provider.dart';
import '../exercise_demo.dart';
import '../exercise_search.dart';
import '../routine_library.dart';
import '../routines_data.dart';
import '../start_workout.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../app/theme/app_spacing.dart';

/// One workout day ("Leg Day"): the exercises with last time's numbers filled in. Change what you
/// did differently (an extra 10 kg on leg press), then "Mark done". Edit mode adds, removes and
/// renames exercises; those changes are saved to the day for next time.
class RoutineDetailView extends ConsumerStatefulWidget {
  final String routineId;
  final DateTime day;
  const RoutineDetailView({super.key, required this.routineId, required this.day});

  @override
  ConsumerState<RoutineDetailView> createState() => _RoutineDetailViewState();
}

class _RoutineDetailViewState extends ConsumerState<RoutineDetailView> {
  Routine? _routine; // working copy
  List<RoutineExercise> _values = [];
  bool _editing = false;
  bool _dirtyPlan = false;
  bool _saving = false;
  late DateTime _day = widget.day;

  void _load(Routine r, WorkoutInsights ins) {
    _routine = r;
    _values = [for (final e in r.exercises) ins.prefill(e)];
  }

  Future<void> _savePlan() async {
    final r = _routine;
    if (r == null || !_dirtyPlan) return;
    final plan = r.copyWith(exercises: [
      for (var i = 0; i < r.exercises.length; i++)
        r.exercises[i].copyWith(sets: _values[i].sets, reps: _values[i].reps, weightKg: _values[i].weightKg)
    ]);
    await ref.read(personalRepositoryProvider).updatePlan(r.id, plan.toPlanUpdate());
    _dirtyPlan = false;
    await ref.read(personalFitnessProvider.notifier).refreshAll();
  }

  Future<void> _markDone() async {
    final r = _routine;
    if (r == null || _values.isEmpty) return;
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    try {
      if (_dirtyPlan) await _savePlan();
      final online = await ref.read(personalFitnessProvider.notifier).logActivity(routineLogPayload(r, _values, _day));
      ref.invalidate(strengthHistoryProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(online ? '${r.name} logged ✓' : '${r.name} saved offline. It syncs when you are back online.'),
      ));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _startNow() async {
    final r = _routine;
    if (r == null) return;
    if (_dirtyPlan) await _savePlan();
    if (!mounted) return;
    await runRoutine(context, r.copyWith(exercises: _values));
    if (mounted) Navigator.pop(context);
  }

  Future<void> _addExercise() async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ExercisePicker(),
    );
    if (name == null || name.trim().isEmpty || _routine == null) return;
    final e = RoutineExercise(name: name.trim());
    setState(() {
      _routine = _routine!.copyWith(exercises: [..._routine!.exercises, e]);
      _values = [..._values, e];
      _dirtyPlan = true;
    });
  }

  void _remove(int i) {
    final removedPlan = _routine!.exercises[i];
    final removedValue = _values[i];
    setState(() {
      final list = [..._routine!.exercises]..removeAt(i);
      _routine = _routine!.copyWith(exercises: list);
      _values = [..._values]..removeAt(i);
      _dirtyPlan = true;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${removedPlan.name} removed'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (!mounted || _routine == null) return;
            setState(() {
              final at = i.clamp(0, _values.length);
              _routine = _routine!.copyWith(exercises: [..._routine!.exercises]..insert(at, removedPlan));
              _values = [..._values]..insert(at, removedValue);
              _dirtyPlan = true;
            });
          },
        ),
      ));
  }

  void _move(int i, int to) {
    if (to < 0 || to >= _values.length) return;
    HapticFeedback.selectionClick();
    setState(() {
      final list = [..._routine!.exercises];
      list.insert(to, list.removeAt(i));
      _routine = _routine!.copyWith(exercises: list);
      _values = [..._values]..insert(to, _values.removeAt(i));
      _dirtyPlan = true;
    });
  }

  Future<void> _replace(int i) async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ExercisePicker(title: 'Replace ${_routine!.exercises[i].name}'),
    );
    if (name == null || name.trim().isEmpty || _routine == null) return;
    setState(() {
      final e = _routine!.exercises[i];
      final swapped = RoutineExercise(name: name.trim(), sets: e.sets, reps: e.reps);
      _routine = _routine!.copyWith(exercises: [..._routine!.exercises]..[i] = swapped);
      _values = [..._values]..[i] = swapped;
      _dirtyPlan = true;
    });
  }

  Future<void> _rename() async {
    final c = TextEditingController(text: _routine?.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.length < 2) return;
    setState(() {
      _routine = _routine!.copyWith(name: name);
      _dirtyPlan = true;
    });
  }

  Future<void> _deleteRoutine() async {
    final r = _routine;
    if (r == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${r.name}?'),
        content: const Text('Your logged workouts and records stay. Only this day is removed from the list.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(personalFitnessProvider.notifier).archivePlan(r.id);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(now.year - 1), lastDate: now);
    if (d != null) setState(() => _day = DateUtils.dateOnly(d));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final plans = ref.watch(personalFitnessProvider.select((s) => s.plans));
    final history = ref.watch(strengthHistoryProvider);
    final ins = WorkoutInsights.from(history.valueOrNull ?? const []);
    if (_routine == null) {
      final plan = plans.where((pl) => pl['id']?.toString() == widget.routineId).firstOrNull;
      if (plan != null && (history.hasValue || history.hasError)) _load(Routine.fromPlan(plan), ins);
    }
    final r = _routine;
    final isToday = DateUtils.isSameDay(_day, DateTime.now());

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _dirtyPlan) _savePlan();
      },
      child: Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(
          backgroundColor: p.background,
          title: Text(r?.name ?? 'Workout'),
          actions: [
            if (r != null)
              TextButton.icon(
                icon: Icon(_editing ? LucideIcons.check : LucideIcons.pencil, size: 18),
                label: Text(_editing ? 'Done' : 'Edit'),
                onPressed: () async {
                  if (_editing && _dirtyPlan) await _savePlan();
                  setState(() => _editing = !_editing);
                },
              ),
            if (r != null)
              PopupMenuButton<String>(
                onSelected: (v) => v == 'rename' ? _rename() : _deleteRoutine(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(value: 'delete', child: Text('Remove this day')),
                ],
              ),
          ],
        ),
        body: r == null
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ActionChip(
                      avatar: const Icon(LucideIcons.calendar, size: 16, color: AppColors.primary),
                      label: Text(isToday ? 'Today' : DateFormat.MMMEd().format(_day)),
                      onPressed: _pickDay,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _editing
                        ? 'Remove, reorder or add exercises. Saved for next time.'
                        : 'Last time\'s numbers are filled in. Change anything you did differently. Swipe left to remove, ⋮ to replace or move.',
                    style: AppTypography.caption.copyWith(color: p.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < _values.length; i++)
                    Dismissible(
                      key: ValueKey('swipe-${_values[i].name}-$i-${_values.length}'),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) => _remove(i),
                      background: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(LucideIcons.trash2, color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Text('Remove', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                      child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ExerciseRow(
                        key: ValueKey('${_values[i].name}-$i'),
                        onReplace: () => _replace(i),
                        onMoveUp: i > 0 ? () => _move(i, i - 1) : null,
                        onMoveDown: i < _values.length - 1 ? () => _move(i, i + 1) : null,
                        value: _values[i],
                        pr: ins.prByExercise[_values[i].name.toLowerCase()],
                        last: ins.lastByExercise[_values[i].name.toLowerCase()],
                        editing: _editing,
                        onChanged: (v) => setState(() {
                          _values[i] = v;
                          _dirtyPlan = true;
                        }),
                        onRemove: () => _remove(i),
                      ),
                    ),
                    ),
                  OutlinedButton.icon(
                    onPressed: _addExercise,
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: const Text('Add exercise'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      minimumSize: const Size.fromHeight(46),
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: r == null
            ? null
            : SafeArea(
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: RepsiButton(
                      text: 'Already done',
                      leadingIcon: const Icon(LucideIcons.circleCheck, size: 20),
                      variant: isToday ? RepsiButtonVariant.outline : RepsiButtonVariant.primary,
                      isFullWidth: true,
                      isLoading: _saving,
                      onPressed: _saving || _values.isEmpty ? null : _markDone,
                    ),
                  ),
                  if (isToday) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: RepsiButton(
                        text: 'Start',
                        isFullWidth: true,
                        leadingIcon: const Icon(LucideIcons.play, size: 18),
                        onPressed: _saving || _values.isEmpty ? null : _startNow,
                      ),
                    ),
                  ],
                ]),
              ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  final RoutineExercise value;
  final double? pr;
  final LoggedValues? last;
  final bool editing;
  final ValueChanged<RoutineExercise> onChanged;
  final VoidCallback onRemove;
  final VoidCallback onReplace;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  const _ExerciseRow(
      {super.key,
      required this.value,
      required this.pr,
      required this.last,
      required this.editing,
      required this.onChanged,
      required this.onRemove,
      required this.onReplace,
      this.onMoveUp,
      this.onMoveDown});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final w = value.weightKg;
    final lastText = last == null
        ? 'First time'
        : 'Last: ${last!.sets}×${last!.reps}${last!.weightKg != null ? ' @ ${_kg(last!.weightKg!)} kg' : ''}';
    final isPr = w != null && (pr == null || w > pr!);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: p.cardBorder),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Semantics(
            button: true,
            label: 'How to do ${value.name}',
            child: GestureDetector(
              onTap: () => showExerciseGuide(context, value.name),
              child: ExerciseDemo(name: value.name, size: 52),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: () => showExerciseGuide(context, value.name),
              child: Text(value.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
            ),
          ),
          if (pr != null && pr! > 0)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(LucideIcons.trophy, size: 13, color: AppColors.primary),
                const SizedBox(width: 3),
                Text('PR ${_kg(pr!)} kg', style: AppTypography.caption.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w800, fontSize: 11)),
              ]),
            ),
          if (editing) ...[
            IconButton(
              tooltip: 'Move up',
              visualDensity: VisualDensity.compact,
              icon: Icon(LucideIcons.arrowUp, size: 18, color: onMoveUp == null ? p.textDisabled : p.text),
              onPressed: onMoveUp,
            ),
            IconButton(
              tooltip: 'Remove ${value.name}',
              visualDensity: VisualDensity.compact,
              icon: const Icon(LucideIcons.trash2, size: 18, color: AppColors.error),
              onPressed: onRemove,
            ),
          ] else
            PopupMenuButton<String>(
              tooltip: 'Exercise options',
              icon: Icon(LucideIcons.ellipsisVertical, size: 18, color: p.textSecondary),
              onSelected: (v) => switch (v) {
                'guide' => showExerciseGuide(context, value.name),
                'replace' => onReplace(),
                'up' => onMoveUp?.call(),
                'down' => onMoveDown?.call(),
                _ => onRemove(),
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'guide', child: ListTile(dense: true, leading: Icon(LucideIcons.circlePlay, size: 18), title: Text('How to do it'))),
                const PopupMenuItem(value: 'replace', child: ListTile(dense: true, leading: Icon(LucideIcons.replace, size: 18), title: Text('Replace exercise'))),
                if (onMoveUp != null)
                  const PopupMenuItem(value: 'up', child: ListTile(dense: true, leading: Icon(LucideIcons.arrowUp, size: 18), title: Text('Move up'))),
                if (onMoveDown != null)
                  const PopupMenuItem(value: 'down', child: ListTile(dense: true, leading: Icon(LucideIcons.arrowDown, size: 18), title: Text('Move down'))),
                const PopupMenuItem(
                    value: 'remove',
                    child: ListTile(dense: true, leading: Icon(LucideIcons.trash2, size: 18, color: AppColors.error), title: Text('Remove'))),
              ],
            ),
        ]),
        Text(lastText, style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
        const SizedBox(height: 10),
        Row(children: [
          _Stepper(
            label: 'Sets',
            text: '${value.sets}',
            onMinus: value.sets > 1 ? () => onChanged(value.copyWith(sets: value.sets - 1)) : null,
            onPlus: value.sets < 20 ? () => onChanged(value.copyWith(sets: value.sets + 1)) : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _Field(
              label: 'Reps',
              initial: value.reps,
              keyboard: TextInputType.text,
              onChanged: (t) => onChanged(value.copyWith(reps: t.trim().isEmpty ? '10' : t.trim())),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _Field(
              label: isPr && pr != null ? 'kg · new PR!' : 'kg',
              initial: w == null ? '' : _kg(w),
              highlight: isPr && pr != null,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (t) {
                final v = double.tryParse(t.replaceAll(',', '.'));
                onChanged(v == null ? value.copyWith(clearWeight: true) : value.copyWith(weightKg: v));
              },
            ),
          ),
        ]),
      ]),
    );
  }
}

String _kg(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

class _Stepper extends StatelessWidget {
  final String label;
  final String text;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  const _Stepper({required this.label, required this.text, this.onMinus, this.onPlus});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 48,
      decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(tooltip: 'Fewer $label', visualDensity: VisualDensity.compact, icon: const Icon(LucideIcons.minus, size: 16), onPressed: onMinus),
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(text, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
          Text(label, style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 10)),
        ]),
        IconButton(tooltip: 'More $label', visualDensity: VisualDensity.compact, icon: const Icon(LucideIcons.plus, size: 16), onPressed: onPlus),
      ]),
    );
  }
}

class _Field extends StatefulWidget {
  final String label;
  final String initial;
  final TextInputType keyboard;
  final ValueChanged<String> onChanged;
  final bool highlight;
  const _Field({required this.label, required this.initial, required this.keyboard, required this.onChanged, this.highlight = false});

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TextField(
      controller: _c,
      keyboardType: widget.keyboard,
      textAlign: TextAlign.center,
      style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800),
      decoration: InputDecoration(
        isDense: true,
        labelText: widget.label,
        labelStyle: TextStyle(color: widget.highlight ? AppColors.primary : null),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusInput)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusInput), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
      ),
      onChanged: widget.onChanged,
    );
  }
}

/// Library by muscle group, with search, plus "add your own".
class _ExercisePicker extends StatefulWidget {
  const _ExercisePicker({this.title = 'Add exercise'});
  final String title;

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  final _q = TextEditingController();
  String _group = exerciseLibrary.keys.first;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final q = _q.text.trim().toLowerCase();
    final all = [for (final l in exerciseLibrary.values) ...l];
    final list = q.isEmpty ? exerciseLibrary[_group]! : searchExercises(q, all);
    final suggestion = q.isEmpty ? null : didYouMean(q, all);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, style: AppTypography.headingSmall.copyWith(color: p.text, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          TextField(
            controller: _q,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(prefixIcon: Icon(LucideIcons.search, size: 18), hintText: 'Search or type your own'),
            onChanged: (_) => setState(() {}),
            onSubmitted: (t) => t.trim().length >= 2 ? Navigator.pop(context, t.trim()) : null,
          ),
          const SizedBox(height: 10),
          if (q.isEmpty)
            SizedBox(
              height: 40,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final g in exerciseLibrary.keys)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(g),
                      selected: g == _group,
                      showCheckmark: false,
                      selectedColor: AppColors.primary,
                      labelStyle: AppTypography.caption.copyWith(color: g == _group ? AppColors.onPrimary : p.text, fontWeight: FontWeight.w700),
                      onSelected: (_) => setState(() => _group = g),
                    ),
                  ),
              ]),
            ),
          Expanded(
            child: ListView(children: [
              if (suggestion != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: p.primarySoft,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    child: ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                      leading: const Icon(LucideIcons.spellCheck, color: AppColors.primary),
                      title: Text.rich(TextSpan(children: [
                        const TextSpan(text: 'Did you mean '),
                        TextSpan(text: suggestion, style: const TextStyle(fontWeight: FontWeight.w800)),
                        const TextSpan(text: '?'),
                      ])),
                      onTap: () => Navigator.pop(context, suggestion),
                    ),
                  ),
                ),
              if (q.length >= 2 && !list.any((e) => e.toLowerCase() == q))
                ListTile(
                  leading: const Icon(LucideIcons.plus, color: AppColors.primary),
                  title: Text('Add "${_q.text.trim()}"', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Your own exercise'),
                  onTap: () => Navigator.pop(context, _q.text.trim()),
                ),
              for (final e in list)
                ListTile(
                  leading: GestureDetector(
                    onTap: () => showExerciseGuide(context, e),
                    child: ExerciseDemo(name: e, size: 44, animate: false, radius: BorderRadius.circular(AppSpacing.radiusLg)),
                  ),
                  title: Text(e),
                  subtitle: guideFor(e) == null ? null : Text(_levelLabel(guideFor(e)!.level)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'How to do $e',
                      icon: const Icon(LucideIcons.circlePlay, size: 20),
                      onPressed: () => showExerciseGuide(context, e),
                    ),
                    const Icon(LucideIcons.plus, size: 18),
                  ]),
                  onTap: () => Navigator.pop(context, e),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

String _levelLabel(String level) => switch (level) {
      'beginner' => 'Beginner',
      'intermediate' => 'Intermediate',
      _ => 'Advanced',
    };
