import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../settings/owner_tool_ui.dart';
import 'owner_exercise_library_view.dart';
import 'owner_workouts_api.dart';

/// Builds or edits a gym program: its details, its days and the exercises in each day. Saving keeps a
/// draft; publishing makes it assignable. Members already on the program keep the version they have
/// (the server pins published versions). Pops `true` once something was saved.
class OwnerProgramEditorView extends ConsumerStatefulWidget {
  const OwnerProgramEditorView({super.key, this.programId});
  final String? programId;

  @override
  ConsumerState<OwnerProgramEditorView> createState() => _OwnerProgramEditorViewState();
}

class _OwnerProgramEditorViewState extends ConsumerState<OwnerProgramEditorView> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _weeks = TextEditingController();
  String _objective = 'general_fitness';
  String _difficulty = 'beginner';
  final List<ProgramDay> _days = [];

  late bool _loading = widget.programId != null;
  String? _loadError;
  bool _dirty = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.programId == null) {
      _days.add(ProgramDay(name: 'Day 1'));
    } else {
      _load();
    }
    for (final c in [_name, _description, _weeks]) {
      c.addListener(_touch);
    }
  }

  void _touch() {
    if (!_dirty && !_loading && mounted) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _weeks]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final d = await ref.read(ownerWorkoutsApiProvider).program(widget.programId!);
      if (!mounted) return;
      // Set the fields while still "loading", so filling them does not count as a change.
      _name.text = d.name;
      _description.text = d.description ?? '';
      _weeks.text = d.durationWeeks?.toString() ?? '';
      setState(() {
        _objective = d.objective ?? 'general_fitness';
        _difficulty = d.difficulty;
        _days
          ..clear()
          ..addAll(d.days);
        _loading = false;
        _dirty = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = ownerErrorText(e, 'Could not open this program.');
      });
    }
  }

  void _change(VoidCallback fn) => setState(() {
        fn();
        _dirty = true;
        _error = null;
      });

  /// What stops this program from being published, in plain words. The server checks the same.
  String? _publishProblem() {
    var training = 0;
    for (final d in _days) {
      if (d.isRest) continue;
      if (d.items.isEmpty) return '${d.name} has no exercises. Add some, or make it a rest day.';
      training++;
    }
    return training == 0 ? 'Add at least one training day with exercises.' : null;
  }

  Future<void> _save({required bool publish}) async {
    if (!_form.currentState!.validate()) return;
    final problem = publish ? _publishProblem() : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(ownerWorkoutsApiProvider).saveProgram(widget.programId, {
        'name': _name.text.trim(),
        'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
        'objective': _objective,
        'difficulty': _difficulty,
        'duration_weeks': int.tryParse(_weeks.text.trim()),
        'days': [for (final d in _days) d.toJson()],
        'publish': publish,
      });
      if (!mounted) return;
      showOwnerSnack(context, publish ? '${_name.text.trim()} published' : '${_name.text.trim()} saved as a draft');
      setState(() => _dirty = false);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = ownerErrorText(e, 'Could not save this program.');
        });
      }
    }
  }

  Future<void> _addExercise(ProgramDay day) async {
    final picked = await Navigator.of(context).push<GymExercise>(
      MaterialPageRoute(builder: (_) => const OwnerExerciseLibraryView(pick: true)),
    );
    if (picked != null && mounted) _change(() => day.items.add(ProgramItem.forExercise(picked)));
  }

  Future<void> _editItem(ProgramDay day, int index) async {
    final edited = await RepsiBottomSheet.show<ProgramItem>(
      context: context,
      title: day.items[index].exerciseName,
      child: _ItemForm(item: day.items[index]),
    );
    if (edited != null && mounted) _change(() => day.items[index] = edited);
  }

  Future<void> _renameDay(ProgramDay day) async {
    final controller = TextEditingController(text: day.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Name this day'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 150,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Push day', counterText: ''),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Save name')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty && mounted) _change(() => day.name = name.trim());
  }

  Future<void> _removeDay(ProgramDay day) async {
    if (day.items.isNotEmpty) {
      final ok = await confirmOwnerAction(
        context,
        title: 'Remove ${day.name}?',
        message: 'Its ${day.items.length} exercises are removed from this program.',
        confirmLabel: 'Remove day',
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    _change(() => _days.remove(day));
  }

  Future<void> _toggleRest(ProgramDay day) async {
    if (!day.isRest && day.items.isNotEmpty) {
      final ok = await confirmOwnerAction(
        context,
        title: 'Make ${day.name} a rest day?',
        message: 'A rest day has no exercises, so its ${day.items.length} exercises are removed.',
        confirmLabel: 'Make rest day',
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    _change(() {
      day.isRest = !day.isRest;
      if (day.isRest) day.items.clear();
    });
  }

  Future<void> _leave() async {
    final ok = await confirmOwnerAction(
      context,
      title: 'Leave without saving?',
      message: 'Your changes to this program will be lost.',
      confirmLabel: 'Leave',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _dirty = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _leave();
      },
      child: Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(
          backgroundColor: p.background,
          title: Text(widget.programId == null ? 'New program' : 'Edit program',
              style: AppTypography.heading.copyWith(color: p.text)),
        ),
        bottomNavigationBar: _loading || _loadError != null ? null : _saveBar(p),
        body: _loading
            ? const OwnerSkeletonPage()
            : _loadError != null
                ? RepsiErrorState(message: _loadError!, onRetry: _load)
                : Form(
                    key: _form,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                      children: [
                        OwnerPageWidth(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            _details(p),
                            const SizedBox(height: 20),
                            for (var i = 0; i < _days.length; i++) _dayCard(p, i),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: RepsiButton(
                                text: 'Add a day',
                                variant: RepsiButtonVariant.outline,
                                leadingIcon: Icon(LucideIcons.plus, size: 16, color: p.text),
                                onPressed: _days.length >= 28
                                    ? null
                                    : () => _change(() => _days.add(ProgramDay(name: 'Day ${_days.length + 1}'))),
                              ),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _saveBar(RepsiPalette p) => SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.border))),
          // heightFactor keeps the bar as tall as its buttons; a plain Align would fill the screen.
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kOwnerMaxWidth),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_error != null) ...[OwnerNotice(_error!, tone: OwnerPillTone.error), const SizedBox(height: 10)],
                Row(children: [
                  Expanded(
                    child: RepsiButton(
                      text: 'Save draft',
                      isFullWidth: true,
                      variant: RepsiButtonVariant.outline,
                      onPressed: _saving ? null : () => _save(publish: false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: RepsiButton(
                      text: 'Publish',
                      isFullWidth: true,
                      isLoading: _saving,
                      onPressed: _saving ? null : () => _save(publish: true),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      );

  Widget _details(RepsiPalette p) => LayoutBuilder(builder: (context, c) {
        final goal = WorkoutDropdown(
          label: 'Goal',
          value: _objective,
          options: programGoals,
          onChanged: (v) => _change(() => _objective = v),
        );
        final level = WorkoutDropdown(
          label: 'Level',
          value: _difficulty,
          options: workoutLevels,
          onChanged: (v) => _change(() => _difficulty = v),
        );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RepsiTextField(
            controller: _name,
            label: 'Program name',
            hintText: 'Four-day strength',
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v ?? '').trim().length < 2 ? 'Enter a name' : null,
          ),
          const SizedBox(height: 14),
          RepsiTextField(controller: _description, label: 'Description', maxLines: 3, minLines: 1),
          const SizedBox(height: 14),
          if (c.maxWidth >= 480)
            Row(children: [Expanded(child: goal), const SizedBox(width: 12), Expanded(child: level)])
          else ...[goal, const SizedBox(height: 14), level],
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _weeks,
            label: 'Length in weeks (optional)',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return null;
              final n = int.tryParse(t) ?? 0;
              return n >= 1 && n <= 104 ? null : 'Enter 1 to 104 weeks';
            },
          ),
        ]);
      });

  Widget _dayCard(RepsiPalette p, int i) {
    final day = _days[i];
    return Container(
      key: ObjectKey(day),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
      decoration: BoxDecoration(color: p.surface, border: Border.all(color: p.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              onTap: () => _renameDay(day),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(day.name,
                    style: AppTypography.sectionHeading.copyWith(color: p.text, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          if (day.isRest) const OwnerPill('Rest day'),
          PopupMenuButton<String>(
            tooltip: 'Day options',
            icon: Icon(LucideIcons.ellipsis, size: 20, color: p.textSecondary),
            onSelected: (v) {
              switch (v) {
                case 'rename':
                  _renameDay(day);
                case 'rest':
                  _toggleRest(day);
                case 'copy':
                  _change(() => _days.insert(i + 1, day.copy()));
                case 'up':
                  _change(() => _days.insert(i - 1, _days.removeAt(i)));
                case 'down':
                  _change(() => _days.insert(i + 1, _days.removeAt(i)));
                case 'remove':
                  _removeDay(day);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'rest', child: Text(day.isRest ? 'Make it a training day' : 'Make it a rest day')),
              if (_days.length < 28) const PopupMenuItem(value: 'copy', child: Text('Copy this day')),
              if (i > 0) const PopupMenuItem(value: 'up', child: Text('Move up')),
              if (i < _days.length - 1) const PopupMenuItem(value: 'down', child: Text('Move down')),
              const PopupMenuItem(value: 'remove', child: Text('Remove day')),
            ],
          ),
        ]),
        if (!day.isRest) ...[
          for (var n = 0; n < day.items.length; n++) _itemRow(p, day, n),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: day.items.length >= 40 ? null : () => _addExercise(day),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('Add exercise'),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _itemRow(RepsiPalette p, ProgramDay day, int n) {
    final item = day.items[n];
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: p.borderLight))),
      child: Row(children: [
        Expanded(
          child: InkWell(
            onTap: () => _editItem(day, n),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.exerciseName, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                Text(item.summary, style: AppTypography.caption.copyWith(color: p.textSecondary)),
              ]),
            ),
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'Exercise options',
          icon: Icon(LucideIcons.ellipsisVertical, size: 18, color: p.textMuted),
          onSelected: (v) {
            switch (v) {
              case 'edit':
                _editItem(day, n);
              case 'up':
                _change(() => day.items.insert(n - 1, day.items.removeAt(n)));
              case 'down':
                _change(() => day.items.insert(n + 1, day.items.removeAt(n)));
              case 'remove':
                _change(() => day.items.removeAt(n));
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit sets and reps')),
            if (n > 0) const PopupMenuItem(value: 'up', child: Text('Move up')),
            if (n < day.items.length - 1) const PopupMenuItem(value: 'down', child: Text('Move down')),
            const PopupMenuItem(value: 'remove', child: Text('Remove')),
          ],
        ),
      ]),
    );
  }
}

class _ItemForm extends StatefulWidget {
  const _ItemForm({required this.item});
  final ProgramItem item;

  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<_ItemForm> {
  static const _numbers = {
    'sets': ('Sets', 1.0, 20.0),
    'reps_min': ('Reps from', 1.0, 200.0),
    'reps_max': ('Reps to', 1.0, 200.0),
    'target_weight_kg': ('Weight (kg)', 0.0, 1000.0),
    'duration_seconds': ('Time (seconds)', 1.0, 21600.0),
    'distance_m': ('Distance (metres)', 1.0, 200000.0),
    'rest_seconds': ('Rest (seconds)', 0.0, 1800.0),
  };
  static const _decimal = {'target_weight_kg', 'distance_m'};

  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields = {
    for (final k in _numbers.keys) k: TextEditingController(text: plainNumber(widget.item.fields[k])),
  };
  late final _tempo = TextEditingController(text: widget.item.fields['tempo']?.toString());
  late final _notes = TextEditingController(text: widget.item.fields['notes']?.toString());
  late final _group = TextEditingController(text: widget.item.fields['group_label']?.toString());
  late String _section = widget.item.fields['section']?.toString() ?? 'main';
  late String _groupType = widget.item.fields['group_type']?.toString() ?? 'none';
  String? _error;

  @override
  void dispose() {
    for (final c in [..._fields.values, _tempo, _notes, _group]) {
      c.dispose();
    }
    super.dispose();
  }

  void _done() {
    if (!_form.currentState!.validate()) return;
    final values = {for (final e in _fields.entries) e.key: num.tryParse(e.value.text.trim())};
    final lo = values['reps_min'], hi = values['reps_max'];
    if (lo != null && hi != null && lo > hi) {
      setState(() => _error = '“Reps from” is more than “Reps to”.');
      return;
    }
    if ([values['sets'], lo, hi, values['duration_seconds'], values['distance_m']].every((v) => v == null)) {
      setState(() => _error = 'Enter sets, reps, a time or a distance.');
      return;
    }
    if (_groupType != 'none' && _group.text.trim().isEmpty) {
      setState(() => _error = 'Give the group a letter, such as A.');
      return;
    }
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    Navigator.pop(
      context,
      widget.item.withFields({
        ...values,
        'section': _section,
        'group_type': _groupType == 'none' ? null : _groupType,
        'group_label': _groupType == 'none' ? null : _group.text.trim(),
        'tempo': text(_tempo),
        'notes': text(_notes),
      }),
    );
  }

  Widget _number(String key) {
    final (label, min, max) = _numbers[key]!;
    final decimal = _decimal.contains(key);
    return RepsiTextField(
      controller: _fields[key],
      label: label,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.]' : r'[0-9]'))],
      validator: (v) {
        final t = (v ?? '').trim();
        if (t.isEmpty) return null;
        final n = num.tryParse(t);
        return n != null && n >= min && n <= max ? null : '${min.toInt()} to ${max.toInt()}';
      },
    );
  }

  Widget _pair(String a, String b) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _number(a)),
          const SizedBox(width: 12),
          Expanded(child: _number(b)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final tracking = widget.item.trackingType;
    return WorkoutSheetScroll(
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[OwnerNotice(_error!, tone: OwnerPillTone.error), const SizedBox(height: 12)],
          _pair('sets', 'rest_seconds'),
          if (tracking.contains('reps') || widget.item.fields['reps_min'] != null) _pair('reps_min', 'reps_max'),
          if (tracking == 'weight_reps' || widget.item.fields['target_weight_kg'] != null) ...[
            _number('target_weight_kg'),
            const SizedBox(height: 14),
          ],
          if (tracking.contains('duration') ||
              tracking.contains('distance') ||
              widget.item.fields['duration_seconds'] != null ||
              widget.item.fields['distance_m'] != null)
            _pair('duration_seconds', 'distance_m'),
          WorkoutDropdown(
            label: 'Part of the workout',
            value: _section,
            options: const ['warmup', 'main', 'cooldown'],
            labelOf: (v) => switch (v) { 'warmup' => 'Warm-up', 'cooldown' => 'Cool-down', _ => 'Main workout' },
            onChanged: (v) => setState(() => _section = v),
          ),
          const SizedBox(height: 14),
          WorkoutDropdown(
            label: 'Done together with others',
            value: _groupType,
            options: const ['none', 'superset', 'circuit'],
            labelOf: (v) => v == 'none' ? 'No, on its own' : workoutLabel(v),
            onChanged: (v) => setState(() => _groupType = v),
          ),
          if (_groupType != 'none') ...[
            const SizedBox(height: 14),
            RepsiTextField(
              controller: _group,
              label: 'Group letter',
              hintText: 'A',
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [LengthLimitingTextInputFormatter(10)],
            ),
          ],
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _tempo,
            label: 'Tempo (optional)',
            hintText: '3-0-1-0',
            inputFormatters: [LengthLimitingTextInputFormatter(20)],
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _notes,
            label: 'Notes for the member (optional)',
            maxLines: 3,
            minLines: 1,
            inputFormatters: [LengthLimitingTextInputFormatter(1000)],
          ),
          const SizedBox(height: 18),
          RepsiButton(text: 'Done', isFullWidth: true, onPressed: _done),
        ]),
      ),
    );
  }
}
