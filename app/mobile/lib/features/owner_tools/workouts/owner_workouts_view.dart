import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/models/member_model.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_search_field.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../members/providers/member_provider.dart';
import '../../trainer/views/assign_plans_view.dart';
import '../settings/owner_tool_ui.dart';
import 'owner_exercise_library_view.dart';
import 'owner_program_editor_view.dart';
import 'owner_workouts_api.dart';
import '../../../app/theme/app_spacing.dart';

final _day = DateFormat('d MMM');
final _fullDate = DateFormat('EEE, d MMM yyyy');

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).replaceAll('_', ' ');

/// Owner hub for the gym's training: adherence overview, the gym's workout programs (publish,
/// duplicate, archive, assign to members) and the built-in templates. Per-member assignment
/// reuses the trainer flow ([AssignPlansView]); programs are built in [OwnerProgramEditorView] from
/// the exercises in [OwnerExerciseLibraryView].
class OwnerWorkoutsView extends ConsumerStatefulWidget {
  const OwnerWorkoutsView({super.key});

  @override
  ConsumerState<OwnerWorkoutsView> createState() => _OwnerWorkoutsViewState();
}

class _OwnerWorkoutsViewState extends ConsumerState<OwnerWorkoutsView> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _openEditor([String? programId]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => OwnerProgramEditorView(programId: programId)),
    );
    if (saved != true || !mounted) return;
    ref.invalidate(ownerProgramsProvider);
    _tabs.animateTo(1);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text('Workouts & training', style: AppTypography.heading.copyWith(color: p.text)),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(LucideIcons.ellipsis, size: 20),
            onSelected: (v) => v == 'new'
                ? _openEditor()
                : Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => const OwnerExerciseLibraryView())),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'new', child: Text('New program')),
              PopupMenuItem(value: 'exercises', child: Text('Exercises')),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.primary,
          indicatorColor: AppColors.primary,
          unselectedLabelColor: p.textMuted,
          tabs: const [
            Tab(icon: Icon(LucideIcons.chartColumn, size: 18), text: 'Overview'),
            Tab(icon: Icon(LucideIcons.dumbbell, size: 18), text: 'Programs'),
            Tab(icon: Icon(LucideIcons.sparkles, size: 18), text: 'Templates'),
          ],
        ),
      ),
      body: TabBarView(controller: _tabs, children: [
        _OverviewTab(onBrowseTemplates: () => _tabs.animateTo(2)),
        _ProgramsTab(onEdit: _openEditor, onBrowseTemplates: () => _tabs.animateTo(2)),
        _TemplatesTab(onUsed: () => _tabs.animateTo(1)),
      ]),
    );
  }
}

// ─── Overview ──────────────────────────────────────────────────────────

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.onBrowseTemplates});
  final VoidCallback onBrowseTemplates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(ownerTrainingOverviewProvider);
    return data.when(
      loading: () => const _ListSkeleton(header: true),
      error: (e, _) => RepsiErrorState(
        message: ownerErrorText(e, 'Could not load the training overview.'),
        onRetry: () => ref.invalidate(ownerTrainingOverviewProvider),
      ),
      data: (o) => RefreshIndicator(
        onRefresh: () => ref.refresh(ownerTrainingOverviewProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            OwnerPageWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                LayoutBuilder(builder: (context, c) {
                  final cols = c.maxWidth >= 640 ? 4 : 2;
                  final w = (c.maxWidth - (cols - 1) * 10) / cols;
                  final tiles = [
                    (LucideIcons.users, o.scope == 'gym' ? 'Members on plans' : 'Clients on plans', '${o.membersWithPlans}'),
                    (LucideIcons.listChecks, 'Active plans', '${o.activeAssignments}'),
                    (LucideIcons.circleCheck, 'Workouts done (30d)', '${o.sessionsCompleted30d}'),
                    (LucideIcons.target, 'Adherence (30d)', o.adherencePct == null ? '—' : '${o.adherencePct!.round()}%'),
                  ];
                  return Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final t in tiles) SizedBox(width: w, child: _MetricTile(icon: t.$1, label: t.$2, value: t.$3)),
                  ]);
                }),
                const SizedBox(height: 16),
                OwnerSectionCard(
                  icon: LucideIcons.activity,
                  title: o.scope == 'gym' ? 'Members on workout plans' : 'Your clients on workout plans',
                  subtitle: 'Last 30 days, lowest adherence first. Tap a member to assign a plan.',
                  child: o.members.isEmpty
                      ? RepsiEmptyState(
                          icon: LucideIcons.dumbbell,
                          title: 'No active workout plans',
                          message: 'Start from a ready-made Beginner, Intermediate or split template, then assign it to members.',
                          actionLabel: 'Browse templates',
                          onAction: onBrowseTemplates,
                        )
                      : Column(children: [
                          for (final m in o.members)
                            _MemberRow(
                              member: m,
                              showTrainer: o.scope == 'gym',
                              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => AssignPlansView(memberId: m.memberId, memberName: m.memberName),
                              )),
                            ),
                        ]),
                ),
                if (o.sessionsMissed30d > 0)
                  OwnerNotice('${o.sessionsMissed30d} scheduled workouts were missed in the last 30 days.',
                      tone: OwnerPillTone.warning),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: p.cardBorder),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(height: 10),
        Text(value,
            style: AppTypography.display.copyWith(
                color: p.text, fontSize: 24, fontWeight: FontWeight.w800, fontFeatures: const [FontFeature.tabularFigures()])),
        const SizedBox(height: 2),
        Text(label, maxLines: 2, style: AppTypography.caption.copyWith(color: p.textMuted)),
      ]),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.showTrainer, required this.onTap});
  final OverviewMemberRow member;
  final bool showTrainer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pct = member.adherencePct;
    final tone = pct == null
        ? OwnerPillTone.neutral
        : pct >= 75
            ? OwnerPillTone.success
            : pct >= 50
                ? OwnerPillTone.warning
                : OwnerPillTone.error;
    final initial = member.memberName.trim().isEmpty ? '?' : member.memberName.trim()[0].toUpperCase();
    final meta = [
      if (showTrainer) member.trainerName ?? 'No trainer',
      '${member.completed30d} done · ${member.missed30d} missed',
      if (member.lastSessionDate != null) 'last ${_day.format(member.lastSessionDate!)}',
    ].join('  ·  ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.borderLight))),
        child: Row(children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.primary.withValues(alpha: 0.14),
            child: Text(initial, style: AppTypography.body.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(member.memberName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
              Text(meta, maxLines: 2, style: AppTypography.caption.copyWith(color: p.textMuted)),
            ]),
          ),
          const SizedBox(width: 8),
          OwnerPill(pct == null ? 'No data' : '${pct.round()}%', tone: tone),
          Icon(LucideIcons.chevronRight, size: 18, color: p.textMuted),
        ]),
      ),
    );
  }
}

// ─── Programs ──────────────────────────────────────────────────────────

class _ProgramsTab extends ConsumerStatefulWidget {
  const _ProgramsTab({required this.onEdit, required this.onBrowseTemplates});
  final Future<void> Function([String? programId]) onEdit;
  final VoidCallback onBrowseTemplates;

  @override
  ConsumerState<_ProgramsTab> createState() => _ProgramsTabState();
}

class _ProgramsTabState extends ConsumerState<_ProgramsTab> with AutomaticKeepAliveClientMixin {
  String? _status; // null = all active (not archived)
  final Set<String> _busy = {};

  @override
  bool get wantKeepAlive => true;

  void _refreshAll() {
    ref.invalidate(ownerProgramsProvider);
    ref.invalidate(ownerTrainingOverviewProvider);
  }

  Future<void> _run(GymProgram program, String action, String success) async {
    if (action == 'archive') {
      final ok = await confirmOwnerAction(
        context,
        title: 'Archive ${program.name}?',
        message: program.activeAssignments > 0
            ? '${program.activeAssignments} member(s) keep their current plan, but it can no longer be assigned. You can restore it later.'
            : 'It can no longer be assigned. You can restore it later from Archived.',
        confirmLabel: 'Archive',
        destructive: true,
      );
      if (!ok) return;
    }
    setState(() => _busy.add(program.id));
    try {
      await ref.read(ownerWorkoutsApiProvider).action(program.id, action);
      if (mounted) showOwnerSnack(context, success);
      _refreshAll();
    } catch (e) {
      if (mounted) showOwnerSnack(context, ownerErrorText(e, 'That did not work. Try again.'), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(program.id));
    }
  }

  Future<void> _assign(GymProgram program) async {
    final result = await RepsiBottomSheet.show<String>(
      context: context,
      title: 'Assign ${program.name}',
      // Sized inside the sheet so it shrinks when the keyboard opens instead of overflowing.
      child: Builder(builder: (ctx) {
        final full = math.min(MediaQuery.sizeOf(ctx).height * 0.78, 680.0);
        final height = math.max(280.0, full - MediaQuery.viewInsetsOf(ctx).bottom);
        return SizedBox(height: height, child: _AssignSheet(program: program));
      }),
    );
    if (result != null && mounted) {
      showOwnerSnack(context, result);
      _refreshAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final programs = ref.watch(ownerProgramsProvider(_status));
    const filters = <(String?, String)>[(null, 'Active'), ('published', 'Published'), ('draft', 'Drafts'), ('archived', 'Archived')];

    return RefreshIndicator(
      onRefresh: () => ref.refresh(ownerProgramsProvider(_status).future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          OwnerPageWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final f in filters)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f.$2),
                        selected: _status == f.$1,
                        onSelected: (_) => setState(() => _status = f.$1),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              if (_status != 'archived') ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: RepsiButton(
                    text: 'New program',
                    size: RepsiButtonSize.small,
                    variant: RepsiButtonVariant.outline,
                    leadingIcon: Icon(LucideIcons.plus, size: 16, color: context.palette.text),
                    onPressed: widget.onEdit,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              programs.when(
                loading: () => const _ListSkeleton(),
                error: (e, _) => RepsiErrorState(
                  message: ownerErrorText(e, 'Could not load programs.'),
                  onRetry: () => ref.invalidate(ownerProgramsProvider(_status)),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: RepsiEmptyState(
                        icon: LucideIcons.dumbbell,
                        title: _status == 'archived' ? 'Nothing archived' : 'No programs yet',
                        message: _status == 'archived'
                            ? 'Archived programs show up here.'
                            : 'Start from a ready-made template or build your own, then assign it to members.',
                        actionLabel: _status == 'archived' ? null : 'Browse templates',
                        onAction: _status == 'archived' ? null : widget.onBrowseTemplates,
                      ),
                    );
                  }
                  return Column(children: [
                    for (final prog in list)
                      _ProgramCard(
                        program: prog,
                        busy: _busy.contains(prog.id),
                        onAssign: () => _assign(prog),
                        onAction: (a) => switch (a) {
                          'publish' => _run(prog, 'publish', '${prog.name} published'),
                          'duplicate' => _run(prog, 'duplicate', 'Copy of ${prog.name} created as a draft'),
                          'archive' => _run(prog, 'archive', '${prog.name} archived'),
                          'restore' => _run(prog, 'restore', '${prog.name} restored'),
                          _ => widget.onEdit(prog.id),
                        },
                      ),
                  ]);
                },
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard({required this.program, required this.busy, required this.onAssign, required this.onAction});
  final GymProgram program;
  final bool busy;
  final VoidCallback onAssign;
  final void Function(String action) onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pr = program;
    final (String statusLabel, OwnerPillTone statusTone) = switch (pr.status) {
      'published' => ('Published', OwnerPillTone.success),
      'archived' => ('Archived', OwnerPillTone.neutral),
      _ => ('Draft', OwnerPillTone.warning),
    };
    final meta = [
      '${pr.trainingDays} ${pr.trainingDays == 1 ? 'day' : 'days'}',
      '${pr.exerciseCount} ${pr.exerciseCount == 1 ? 'exercise' : 'exercises'}',
      if (pr.durationWeeks != null) '${pr.durationWeeks} weeks',
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: p.cardBorder),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pr.name, style: AppTypography.sectionHeading.copyWith(color: p.text, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                OwnerPill(statusLabel, tone: statusTone),
                OwnerPill(_cap(pr.difficulty)),
                if (pr.objective != null && pr.objective!.isNotEmpty) OwnerPill(_cap(pr.objective!), tone: OwnerPillTone.info),
                if (pr.hasUnpublishedChanges) const OwnerPill('Unpublished changes', tone: OwnerPillTone.warning),
              ]),
            ]),
          ),
          busy
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
              : PopupMenuButton<String>(
                  tooltip: 'More',
                  icon: Icon(LucideIcons.ellipsis, size: 20, color: p.textSecondary),
                  onSelected: onAction,
                  itemBuilder: (_) => [
                    if (!pr.isArchived && (pr.status == 'draft' || pr.hasUnpublishedChanges))
                      PopupMenuItem(value: 'publish', child: Text(pr.status == 'draft' ? 'Publish' : 'Publish changes')),
                    if (!pr.isArchived) const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
                    if (pr.canEdit && !pr.isArchived) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (pr.isArchived)
                      const PopupMenuItem(value: 'restore', child: Text('Restore'))
                    else
                      const PopupMenuItem(value: 'archive', child: Text('Archive')),
                  ],
                ),
        ]),
        if (pr.description != null && pr.description!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(pr.description!,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
          ),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Icon(LucideIcons.dumbbell, size: 14, color: p.textMuted),
          const SizedBox(width: 6),
          Expanded(child: Text(meta, style: AppTypography.caption.copyWith(color: p.textMuted))),
          Icon(LucideIcons.users, size: 14, color: p.textMuted),
          const SizedBox(width: 4),
          Text('${pr.activeAssignments}', style: AppTypography.caption.copyWith(color: p.textMuted, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
        ]),
        if (pr.canAssign) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: RepsiButton(
              text: 'Assign to members',
              size: RepsiButtonSize.small,
              leadingIcon: const Icon(LucideIcons.userPlus, size: 16, color: Colors.white),
              onPressed: busy ? null : onAssign,
            ),
          ),
        ] else if (!pr.isArchived) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text('Publish this program to assign it.', style: AppTypography.caption.copyWith(color: p.warningDark)),
          ),
        ],
      ]),
    );
  }
}

/// Pick members, a start date and training weekdays, then bulk-assign through POST /fitness/assignments.
class _AssignSheet extends ConsumerStatefulWidget {
  const _AssignSheet({required this.program});
  final GymProgram program;

  @override
  ConsumerState<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends ConsumerState<_AssignSheet> {
  static const _weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  final _notes = TextEditingController();
  final Map<String, String> _selected = {}; // id -> name
  final Set<int> _weekdays = {};
  DateTime _start = DateUtils.dateOnly(DateTime.now());
  String _query = '';
  Timer? _debounce;
  bool _loading = true;
  String? _error;
  List<MemberModel> _members = const [];
  bool _submitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final q = _query;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(memberServiceProvider).getMembers(search: q, limit: 50);
      if (!mounted || q != _query) return;
      setState(() {
        _members = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = ownerErrorText(e, 'Could not load members.');
      });
    }
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _query = v.trim();
      _load();
    });
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: today.subtract(const Duration(days: 30)),
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _start = picked);
  }

  Future<void> _submit() async {
    if (_selected.isEmpty) return;
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final res = await ref.read(ownerWorkoutsApiProvider).assign(
            programId: widget.program.id,
            memberIds: _selected.keys.toList(),
            startDate: _start,
            weekdays: (_weekdays.toList()..sort()),
            notes: _notes.text,
          );
      if (!mounted) return;
      if (res.created == 0 && res.skipped.isNotEmpty) {
        setState(() {
          _submitting = false;
          _submitError = 'Nobody was assigned.\n${res.skipped.join('\n')}';
        });
        return;
      }
      final skipped = res.skipped.isEmpty ? '' : ' · ${res.skipped.length} skipped';
      Navigator.of(context).pop('Assigned to ${res.created} ${res.created == 1 ? 'member' : 'members'}$skipped');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = ownerErrorText(e, 'Could not assign the program.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RepsiSearchField(hintText: 'Search members', onChanged: _onSearch),
      const SizedBox(height: 8),
      if (_selected.isNotEmpty)
        SizedBox(
          height: 36,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final e in _selected.entries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InputChip(
                  label: Text(e.value),
                  onDeleted: () => setState(() => _selected.remove(e.key)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ]),
        ),
      Expanded(
        child: _loading
            ? ListView(children: [
                for (var i = 0; i < 5; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: RepsiSkeleton(height: 44, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                  ),
              ])
            : _error != null
                ? RepsiErrorState(message: _error!, onRetry: _load)
                : _members.isEmpty
                    ? RepsiEmptyState(
                        icon: LucideIcons.users,
                        title: _query.isEmpty ? 'No members yet' : 'No matches',
                        message: _query.isEmpty ? 'Add members to assign workout plans.' : 'Try another name or phone number.',
                      )
                    : ListView.builder(
                        itemCount: _members.length,
                        itemBuilder: (_, i) {
                          final m = _members[i];
                          final checked = _selected.containsKey(m.id);
                          return CheckboxListTile(
                            value: checked,
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            activeColor: AppColors.primary,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(m.fullName.isEmpty ? 'Member' : m.fullName,
                                style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              [m.phone, m.status.displayName].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                              style: AppTypography.caption.copyWith(color: p.textMuted),
                            ),
                            onChanged: (v) => setState(() {
                              if (v == true) {
                                if (_selected.length < 100) _selected[m.id] = m.fullName;
                              } else {
                                _selected.remove(m.id);
                              }
                            }),
                          );
                        },
                      ),
      ),
      const Divider(height: 16),
      InkWell(
        onTap: _pickDate,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Icon(LucideIcons.calendar, size: 18, color: p.textSecondary),
            const SizedBox(width: 10),
            Text('Starts', style: AppTypography.body.copyWith(color: p.textSecondary)),
            const Spacer(),
            Text(_fullDate.format(_start), style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronRight, size: 16, color: p.textMuted),
          ]),
        ),
      ),
      const SizedBox(height: 6),
      Text('Training days (optional)', style: AppTypography.caption.copyWith(color: p.textMuted)),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (var d = 0; d < 7; d++)
          FilterChip(
            label: Text(_weekdayLabels[d]),
            selected: _weekdays.contains(d),
            visualDensity: VisualDensity.compact,
            onSelected: (v) => setState(() => v ? _weekdays.add(d) : _weekdays.remove(d)),
          ),
      ]),
      const SizedBox(height: 10),
      RepsiTextField(controller: _notes, hintText: 'Note for the member (optional)', maxLines: 1),
      if (_submitError != null) ...[
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 90),
          child: SingleChildScrollView(child: OwnerNotice(_submitError!, tone: OwnerPillTone.error)),
        ),
      ],
      const SizedBox(height: 10),
      RepsiButton(
        text: _selected.isEmpty
            ? 'Select members'
            : 'Assign to ${_selected.length} ${_selected.length == 1 ? 'member' : 'members'}',
        isFullWidth: true,
        isLoading: _submitting,
        onPressed: _selected.isEmpty || _submitting ? null : _submit,
      ),
    ]);
  }
}

// ─── Templates ─────────────────────────────────────────────────────────

class _TemplatesTab extends ConsumerStatefulWidget {
  const _TemplatesTab({required this.onUsed});
  final VoidCallback onUsed;

  @override
  ConsumerState<_TemplatesTab> createState() => _TemplatesTabState();
}

class _TemplatesTabState extends ConsumerState<_TemplatesTab> {
  String? _busyKey;

  Future<void> _use(WorkoutTemplate t) async {
    setState(() => _busyKey = t.key);
    try {
      final prog = await ref.read(ownerWorkoutsApiProvider).useTemplate(t.key);
      if (!mounted) return;
      ref.invalidate(ownerProgramsProvider);
      showOwnerSnack(context, '${prog.name} added to your programs');
      widget.onUsed();
    } catch (e) {
      if (mounted) showOwnerSnack(context, ownerErrorText(e, 'Could not add this template.'), error: true);
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(ownerWorkoutTemplatesProvider);
    return templates.when(
      loading: () => const _ListSkeleton(),
      error: (e, _) => RepsiErrorState(
        message: ownerErrorText(e, 'Could not load templates.'),
        onRetry: () => ref.invalidate(ownerWorkoutTemplatesProvider),
      ),
      data: (list) => list.isEmpty
          ? const RepsiEmptyState(icon: LucideIcons.sparkles, title: 'No templates', message: 'Templates will appear here.')
          : RefreshIndicator(
              onRefresh: () => ref.refresh(ownerWorkoutTemplatesProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  OwnerPageWidth(
                    child: Column(children: [
                      for (final t in list)
                        _TemplateCard(template: t, busy: _busyKey == t.key, disabled: _busyKey != null, onUse: () => _use(t)),
                    ]),
                  ),
                ],
              ),
            ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template, required this.busy, required this.disabled, required this.onUse});
  final WorkoutTemplate template;
  final bool busy;
  final bool disabled;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = template;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: p.cardBorder),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusLg))),
          tilePadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Text(t.name, style: AppTypography.sectionHeading.copyWith(color: p.text, fontWeight: FontWeight.w700)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              if (t.badge != null && t.badge!.isNotEmpty) OwnerPill(t.badge!, tone: OwnerPillTone.brand),
              OwnerPill(_cap(t.difficulty)),
              OwnerPill('${t.trainingDays} days · ${t.exerciseCount} exercises'),
              if (t.durationWeeks != null) OwnerPill('${t.durationWeeks} weeks'),
            ]),
          ),
          children: [
            if (t.description != null && t.description!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(t.description!, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
              ),
            for (final d in t.days) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(d.name, style: AppTypography.labelLarge.copyWith(color: p.text)),
              ),
              const SizedBox(height: 4),
              for (final ex in d.exercises)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Container(width: 4, height: 4, decoration: BoxDecoration(color: p.textMuted, shape: BoxShape.circle)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(ex, style: AppTypography.bodySmall.copyWith(color: p.textSecondary))),
                  ]),
                ),
              const SizedBox(height: 10),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: RepsiButton(
                text: 'Use this template',
                size: RepsiButtonSize.small,
                isLoading: busy,
                leadingIcon: const Icon(LucideIcons.plus, size: 16, color: Colors.white),
                onPressed: disabled ? null : onUse,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton({this.header = false});
  final bool header;

  @override
  Widget build(BuildContext context) => ListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          OwnerPageWidth(
            child: Column(children: [
              if (header) ...[
                Row(children: [
                  for (var i = 0; i < 2; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: RepsiSkeleton(height: 96, borderRadius: BorderRadius.circular(AppSpacing.radiusLg))),
                  ],
                ]),
                const SizedBox(height: 16),
              ],
              for (var i = 0; i < 4; i++) ...[
                RepsiSkeleton(height: 112, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                const SizedBox(height: 12),
              ],
            ]),
          ),
        ],
      );
}
