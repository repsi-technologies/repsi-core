import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_search_field.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../settings/owner_tool_ui.dart';
import 'owner_workouts_api.dart';
import '../../../app/theme/app_spacing.dart';

String workoutLabel(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).replaceAll('_', ' ');

/// Every exercise the gym can use: REPSI's own list plus the ones this gym added. Owners add, edit
/// and archive their gym's exercises here. With [pick] a tap returns the exercise to the caller
/// (the program editor) instead of opening it.
class OwnerExerciseLibraryView extends ConsumerStatefulWidget {
  const OwnerExerciseLibraryView({super.key, this.pick = false});
  final bool pick;

  @override
  ConsumerState<OwnerExerciseLibraryView> createState() => _OwnerExerciseLibraryViewState();
}

class _OwnerExerciseLibraryViewState extends ConsumerState<OwnerExerciseLibraryView> {
  final _items = <GymExercise>[];
  final _busy = <String>{};
  String _query = '';
  String? _category;
  bool _gymOnly = false;
  int _total = 0;
  int _page = 1;
  int _request = 0; // answers to an older search are dropped
  bool _loading = true;
  String? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final request = ++_request;
    final page = more ? _page + 1 : 1;
    setState(() {
      _loading = true;
      _error = null;
      if (!more) _items.clear();
    });
    try {
      final res = await ref.read(ownerWorkoutsApiProvider).exercises(
            search: _query,
            category: _category,
            gymOnly: _gymOnly,
            // Archived ones are only listed on the gym's own list, where they can be restored.
            includeArchived: _gymOnly && !widget.pick,
            page: page,
          );
      if (!mounted || request != _request) return;
      setState(() {
        _items.addAll(res.items);
        _total = res.total;
        _page = page;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = ownerErrorText(e, 'Could not load the exercises.');
      });
    }
  }

  Future<void> _edit([GymExercise? exercise]) async {
    final saved = await RepsiBottomSheet.show<GymExercise>(
      context: context,
      title: exercise == null ? 'New exercise' : 'Edit exercise',
      child: _ExerciseForm(exercise: exercise),
    );
    if (saved == null || !mounted) return;
    if (widget.pick) {
      Navigator.pop(context, saved);
      return;
    }
    showOwnerSnack(context, '${saved.name} saved');
    _load();
  }

  Future<void> _setArchived(GymExercise e, bool archive) async {
    if (archive) {
      final ok = await confirmOwnerAction(
        context,
        title: 'Archive ${e.name}?',
        message: 'Programs that already use it keep it. You can restore it later.',
        confirmLabel: 'Archive',
        destructive: true,
      );
      if (!ok) return;
    }
    setState(() => _busy.add(e.id));
    try {
      await ref.read(ownerWorkoutsApiProvider).setExerciseArchived(e.id, archive);
      if (!mounted) return;
      showOwnerSnack(context, archive ? '${e.name} archived' : '${e.name} restored');
      _load();
    } catch (err) {
      if (mounted) showOwnerSnack(context, ownerErrorText(err, 'That did not work. Try again.'), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(e.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text(widget.pick ? 'Add exercise' : 'Exercises',
            style: AppTypography.heading.copyWith(color: p.text)),
        actions: [
          TextButton.icon(
            onPressed: _edit,
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('New'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          OwnerPageWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              RepsiSearchField(
                hintText: 'Search exercises',
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 350), () {
                    _query = v.trim();
                    _load();
                  });
                },
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('Added by your gym'),
                      selected: _gymOnly,
                      onSelected: (v) {
                        _gymOnly = v;
                        _load();
                      },
                    ),
                  ),
                  for (final c in exerciseCategories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(workoutLabel(c)),
                        selected: _category == c,
                        onSelected: (v) {
                          _category = v ? c : null;
                          _load();
                        },
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              if (_error != null)
                RepsiErrorState(message: _error!, onRetry: _load)
              else ...[
                for (final e in _items) _row(p, e),
                if (_loading)
                  for (var i = 0; i < (_items.isEmpty ? 6 : 1); i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: RepsiSkeleton(height: 60, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                    )
                else if (_items.isEmpty)
                  RepsiEmptyState(
                    icon: LucideIcons.dumbbell,
                    title: 'No exercises found',
                    message: _gymOnly ? 'Exercises your gym adds show up here.' : 'Try another word, or add your own.',
                    actionLabel: 'New exercise',
                    onAction: _edit,
                  )
                else if (_items.length < _total)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: RepsiButton(
                      text: 'Show more',
                      variant: RepsiButtonVariant.outline,
                      onPressed: () => _load(more: true),
                    ),
                  ),
              ],
            ]),
          ),
        ],
      ),
    );
  }

  Widget _row(RepsiPalette p, GymExercise e) {
    final tap = widget.pick
        ? () => Navigator.pop(context, e)
        : e.canEdit && !e.isArchived
            ? () => _edit(e)
            : null;
    return InkWell(
      onTap: tap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.borderLight))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.name, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
              Text(
                [workoutLabel(e.category), workoutLabel(e.difficulty), ...e.equipment.take(2).map(workoutLabel)]
                    .join(', '),
                style: AppTypography.caption.copyWith(color: p.textMuted),
              ),
            ]),
          ),
          if (e.isArchived)
            const OwnerPill('Archived')
          else if (e.isGymOwned)
            const OwnerPill('Your gym', tone: OwnerPillTone.info),
          if (widget.pick)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Icon(LucideIcons.plus, size: 20, color: p.text),
            )
          else if (_busy.contains(e.id))
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (e.canEdit)
            PopupMenuButton<String>(
              tooltip: 'More',
              icon: Icon(LucideIcons.ellipsis, size: 20, color: p.textSecondary),
              onSelected: (v) => v == 'edit' ? _edit(e) : _setArchived(e, v == 'archive'),
              itemBuilder: (_) => [
                if (!e.isArchived) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                if (e.isArchived)
                  const PopupMenuItem(value: 'restore', child: Text('Restore'))
                else
                  const PopupMenuItem(value: 'archive', child: Text('Archive')),
              ],
            ),
        ]),
      ),
    );
  }
}

class _ExerciseForm extends ConsumerStatefulWidget {
  const _ExerciseForm({this.exercise});
  final GymExercise? exercise;

  @override
  ConsumerState<_ExerciseForm> createState() => _ExerciseFormState();
}

class _ExerciseFormState extends ConsumerState<_ExerciseForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.exercise?.name);
  late final _description = TextEditingController(text: widget.exercise?.raw['description']?.toString());
  late final _steps =
      TextEditingController(text: ((widget.exercise?.raw['instructions'] as List?) ?? const []).join('\n'));
  late final _video = TextEditingController(
      text: widget.exercise?.raw['media_type'] == 'youtube' ? widget.exercise?.raw['media_url']?.toString() : null);
  late String _category = widget.exercise?.category ?? 'chest';
  late String _difficulty = widget.exercise?.difficulty ?? 'beginner';
  late String _tracking = widget.exercise?.trackingType ?? 'weight_reps';
  late final Set<String> _equipment = {...?widget.exercise?.equipment};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _description, _steps, _video]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final video = _video.text.trim();
    final hadVideo = widget.exercise?.raw['media_type'] == 'youtube';
    try {
      final saved = await ref.read(ownerWorkoutsApiProvider).saveExercise(widget.exercise, {
        'name': _name.text.trim(),
        'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
        'category': _category,
        'difficulty': _difficulty,
        'tracking_type': _tracking,
        'equipment': _equipment.toList(),
        'instructions': _steps.text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
        // A picture set earlier stays unless a video link replaces it.
        if (video.isNotEmpty || hadVideo) ...{
          'media_type': video.isEmpty ? null : 'youtube',
          'media_url': video.isEmpty ? null : video,
        },
      });
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = ownerErrorText(e, 'Could not save this exercise.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return WorkoutSheetScroll(
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[OwnerNotice(_error!, tone: OwnerPillTone.error), const SizedBox(height: 12)],
          RepsiTextField(
            controller: _name,
            label: 'Name',
            hintText: 'Landmine press',
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v ?? '').trim().length < 2 ? 'Enter a name' : null,
          ),
          const SizedBox(height: 14),
          WorkoutDropdown(
            label: 'Body part',
            value: _category,
            options: exerciseCategories,
            onChanged: (v) => setState(() => _category = v),
          ),
          const SizedBox(height: 14),
          WorkoutDropdown(
            label: 'Level',
            value: _difficulty,
            options: workoutLevels,
            onChanged: (v) => setState(() => _difficulty = v),
          ),
          const SizedBox(height: 14),
          WorkoutDropdown(
            label: 'What members record',
            value: _tracking,
            options: trackingLabels.keys.toList(),
            labelOf: (v) => trackingLabels[v] ?? v,
            onChanged: (v) => setState(() => _tracking = v),
          ),
          const SizedBox(height: 14),
          Text('Equipment', style: AppTypography.labelLarge.copyWith(color: p.text)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in exerciseEquipment)
              FilterChip(
                label: Text(workoutLabel(e)),
                selected: _equipment.contains(e),
                onSelected: (v) => setState(() => v ? _equipment.add(e) : _equipment.remove(e)),
              ),
          ]),
          const SizedBox(height: 14),
          RepsiTextField(controller: _description, label: 'Description', maxLines: 3, minLines: 1),
          const SizedBox(height: 14),
          RepsiTextField(controller: _steps, label: 'Steps, one per line', maxLines: 6, minLines: 2),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _video,
            label: 'YouTube link',
            hintText: 'https://youtu.be/…',
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 18),
          RepsiButton(text: 'Save exercise', isFullWidth: true, isLoading: _saving, onPressed: _saving ? null : _save),
        ]),
      ),
    );
  }
}

/// Keeps a sheet's form scrollable above the keyboard on short phones.
class WorkoutSheetScroll extends StatelessWidget {
  const WorkoutSheetScroll({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: (mq.size.height - mq.viewInsets.bottom) * 0.78),
      child: SingleChildScrollView(child: child),
    );
  }
}

class WorkoutDropdown extends StatelessWidget {
  const WorkoutDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.labelOf = workoutLabel,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final String Function(String) labelOf;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      dropdownColor: p.surface,
      style: AppTypography.body.copyWith(color: p.text),
      iconEnabledColor: AppColors.primary,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusInput))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusInput)), borderSide: BorderSide(color: p.border)),
      ),
      items: [
        for (final o in {...options, value}) DropdownMenuItem(value: o, child: Text(labelOf(o))),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}
