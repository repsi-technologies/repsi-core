import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_metric_card.dart';
import '../../../shared/widgets/repsi_search_field.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import 'data/crm_api.dart';
import 'instagram_leads_view.dart';
import 'widgets/crm_sheets.dart';
import 'widgets/crm_widgets.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/money.dart';

/// Gym CRM for owners and staff: pipeline, leads, follow-ups and members at risk.
/// Mirrors app/web/app/(workspace)/[workspace]/crm. Conversion always goes through
/// POST /crm/leads/{id}/convert so the server links or creates the one member identity.
class OwnerCrmView extends ConsumerStatefulWidget {
  const OwnerCrmView({super.key});

  @override
  ConsumerState<OwnerCrmView> createState() => _OwnerCrmViewState();
}

class _OwnerCrmViewState extends ConsumerState<OwnerCrmView> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this)..addListener(_onTab);

  void _onTab() {
    if (!_tabs.indexIsChanging) setState(() {});
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _addLead() async {
    final saved = await showAddLeadSheet(context);
    if (saved == true && mounted) {
      invalidateCrm(ref);
      crmToast(context, 'Lead added.');
    }
  }

  Future<void> _addFollowUp([Lead? lead]) async {
    final saved = await showFollowUpSheet(context, lead: lead);
    if (saved == true && mounted) {
      invalidateCrm(ref);
      crmToast(context, 'Follow-up scheduled.');
    }
  }

  Future<void> _openLead(Lead lead) async {
    final result = await showLeadSheet(context, lead);
    if (result == LeadSheetResult.scheduleFollowUp && mounted) await _addFollowUp(lead);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final narrow = MediaQuery.sizeOf(context).width < 420;
    final fab = switch (_tabs.index) {
      0 || 1 => FloatingActionButton.extended(
          heroTag: 'crm-fab',
          onPressed: _addLead,
          icon: const Icon(LucideIcons.userPlus, size: 20),
          label: const Text('New lead'),
        ),
      2 => FloatingActionButton.extended(
          heroTag: 'crm-fab',
          onPressed: _addFollowUp,
          icon: const Icon(LucideIcons.calendarPlus, size: 20),
          label: const Text('Schedule'),
        ),
      _ => null,
    };

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text('CRM & leads', style: AppTypography.heading.copyWith(color: p.text)),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const InstagramLeadsView())),
            icon: const Icon(LucideIcons.megaphone, size: 18),
            label: const Text('Instagram'),
          ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: narrow,
          tabAlignment: narrow ? TabAlignment.start : TabAlignment.fill,
          labelColor: AppColors.primary,
          unselectedLabelColor: p.textMuted,
          indicatorColor: AppColors.primary,
          dividerColor: p.border,
          labelStyle: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w700),
          unselectedLabelStyle: AppTypography.labelLarge,
          tabs: const [
            Tab(text: 'Pipeline'),
            Tab(text: 'Leads'),
            Tab(text: 'Follow-ups'),
            Tab(text: 'At risk'),
          ],
        ),
      ),
      floatingActionButton: fab,
      body: TabBarView(controller: _tabs, children: [
        _PipelineTab(onOpenLead: _openLead, onAddLead: _addLead),
        _LeadsTab(onOpenLead: _openLead, onAddLead: _addLead),
        _FollowUpsTab(onAdd: _addFollowUp),
        const _AtRiskTab(),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Pipeline
// ---------------------------------------------------------------------------------------------

class _PipelineTab extends ConsumerStatefulWidget {
  const _PipelineTab({required this.onOpenLead, required this.onAddLead});
  final ValueChanged<Lead> onOpenLead;
  final VoidCallback onAddLead;

  @override
  ConsumerState<_PipelineTab> createState() => _PipelineTabState();
}

class _PipelineTabState extends ConsumerState<_PipelineTab> with AutomaticKeepAliveClientMixin {
  String? _stage;

  @override
  bool get wantKeepAlive => true;

  Future<void> _refresh() {
    ref.invalidate(crmDashboardProvider);
    return ref.refresh(crmPipelineProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.palette;
    final pipeline = ref.watch(crmPipelineProvider);

    return CrmScrollBody(
      onRefresh: _refresh,
      children: [
        const _DashboardGrid(),
        const SizedBox(height: 8),
        pipeline.when(
          loading: () => const Padding(padding: EdgeInsets.only(top: 8), child: CrmListSkeleton(rows: 4)),
          error: (e, _) => RepsiErrorState(
            message: crmError(e, 'Could not load the pipeline.'),
            onRetry: () => ref.invalidate(crmPipelineProvider),
          ),
          data: (stages) {
            final total = stages.fold<int>(0, (a, s) => a + s.count);
            if (total == 0) {
              return _NoLeadsYet(onAdd: widget.onAddLead);
            }
            final selected = _stage ??
                stages.firstWhere((s) => s.count > 0 && s.stage != 'converted' && s.stage != 'lost',
                    orElse: () => stages.firstWhere((s) => s.count > 0)).stage;
            final current = stages.firstWhere((s) => s.stage == selected, orElse: () => stages.first);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const CrmSectionLabel('Pipeline'),
              _Funnel(stages: stages, selected: current.stage, onSelect: (s) => setState(() => _stage = s)),
              const SizedBox(height: 16),
              CrmSectionLabel(
                '${current.title} · ${current.count}',
                trailing: current.totalValue > 0
                    ? Text(Money.compact(current.totalValue),
                        style: AppTypography.labelMedium.copyWith(color: p.textSecondary, fontWeight: FontWeight.w700))
                    : null,
              ),
              if (current.leads.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text('No leads in this stage.',
                      textAlign: TextAlign.center, style: AppTypography.bodySmall.copyWith(color: p.textMuted)),
                )
              else
                for (final l in current.leads) LeadTile(lead: l, showStage: false, onTap: () => widget.onOpenLead(l)),
            ]);
          },
        ),
      ],
    );
  }
}

class _NoLeadsYet extends StatelessWidget {
  const _NoLeadsYet({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return RepsiEmptyState(
      icon: LucideIcons.funnel,
      title: 'No leads yet',
      message: 'Add walk-ins, messages and referrals here, then move them through the pipeline until they join.',
      actionLabel: 'Add your first lead',
      onAction: onAdd,
    );
  }
}

class _DashboardGrid extends ConsumerWidget {
  const _DashboardGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final dash = ref.watch(crmDashboardProvider);
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 640 ? 4 : 2;
      Widget grid(List<Widget> tiles) => GridView.count(
            crossAxisCount: cols,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: (c.maxWidth / cols) / 92,
            children: tiles,
          );
      return dash.when(
        loading: () => grid([for (var i = 0; i < 4; i++) RepsiSkeleton(height: 92, borderRadius: BorderRadius.circular(AppSpacing.radiusLg))]),
        // The pipeline below shows its own error with retry; keep the header quiet.
        error: (_, __) => const SizedBox.shrink(),
        data: (d) => grid([
          RepsiMetricCard(
            title: 'Leads',
            value: '${d.totalLeads}',
            icon: LucideIcons.users,
            subtitle: '${d.newLeads} new',
          ),
          RepsiMetricCard(
            title: 'Conversion',
            value: '${d.conversionRatePct.toStringAsFixed(d.conversionRatePct % 1 == 0 ? 0 : 1)}%',
            icon: LucideIcons.trendingUp,
            iconColor: p.success,
          ),
          RepsiMetricCard(
            title: d.overdueFollowUps > 0 ? 'Due today · ${d.overdueFollowUps} late' : 'Due today',
            value: '${d.followUpsDueToday}',
            icon: LucideIcons.alarmClock,
            iconColor: d.overdueFollowUps > 0 ? p.error : p.warning,
          ),
          RepsiMetricCard(
            title: 'Pipeline value',
            value: Money.compact(d.pipelineValue),
            icon: LucideIcons.wallet,
            iconColor: p.info,
          ),
        ]),
      );
    });
  }
}

/// Stage selector with proportional bars: a compact funnel that works on a 360 px phone.
class _Funnel extends StatelessWidget {
  const _Funnel({required this.stages, required this.selected, required this.onSelect});
  final List<PipelineStage> stages;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final max = stages.fold<int>(1, (a, s) => s.count > a ? s.count : a);
    return RepsiCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(children: [
        for (final s in stages)
          InkWell(
            onTap: () => onSelect(s.stage),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              color: s.stage == selected ? p.primarySoft.withValues(alpha: 0.6) : null,
              child: Row(children: [
                SizedBox(
                  width: 118,
                  child: Text(s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        color: s.stage == selected ? AppColors.primary : p.text,
                        fontWeight: s.stage == selected ? FontWeight.w700 : FontWeight.w500,
                      )),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    child: LinearProgressIndicator(
                      value: s.count / max,
                      minHeight: 8,
                      backgroundColor: p.surfaceSubtle,
                      color: _stageColor(context, s.stage),
                    ),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text('${s.count}',
                      textAlign: TextAlign.right,
                      style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
      ]),
    );
  }

  static Color _stageColor(BuildContext context, String stage) {
    final p = context.palette;
    return switch (stage) {
      'converted' => p.success,
      'lost' => p.error,
      'trial' || 'negotiation' => p.warning,
      'new' => p.info,
      _ => AppColors.primary,
    };
  }
}

// ---------------------------------------------------------------------------------------------
// Leads
// ---------------------------------------------------------------------------------------------

class _LeadsTab extends ConsumerStatefulWidget {
  const _LeadsTab({required this.onOpenLead, required this.onAddLead});
  final ValueChanged<Lead> onOpenLead;
  final VoidCallback onAddLead;

  @override
  ConsumerState<_LeadsTab> createState() => _LeadsTabState();
}

class _LeadsTabState extends ConsumerState<_LeadsTab> with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _status;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = v.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.palette;
    final key = (query: _query, status: _status);
    final leads = ref.watch(crmLeadsProvider(key));

    return CrmScrollBody(
      onRefresh: () => ref.refresh(crmLeadsProvider(key).future),
      children: [
        RepsiSearchField(
          controller: _search,
          hintText: 'Search name, phone or email',
          onChanged: _onSearch,
          onClear: () {
            _debounce?.cancel();
            setState(() => _query = '');
          },
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (value, label) in <(String?, String)>[(null, 'All'), ...leadStages])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _status == value,
                  showCheckmark: false,
                  selectedColor: p.primarySoft,
                  side: BorderSide(color: _status == value ? AppColors.primary : p.border),
                  onSelected: (_) => setState(() => _status = value),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        leads.when(
          loading: () => const CrmListSkeleton(),
          error: (e, _) => RepsiErrorState(
            message: crmError(e, 'Could not load leads.'),
            onRetry: () => ref.invalidate(crmLeadsProvider(key)),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              final filtered = _query.isNotEmpty || _status != null;
              return RepsiEmptyState(
                icon: filtered ? LucideIcons.searchX : LucideIcons.userPlus,
                title: filtered ? 'No matching leads' : 'No leads yet',
                message: filtered
                    ? 'Try another name or number, or clear the filter.'
                    : 'Every lead you add here can be followed up and converted into a member.',
                actionLabel: filtered ? 'Clear filters' : 'Add a lead',
                onAction: filtered
                    ? () {
                        _search.clear();
                        setState(() {
                          _query = '';
                          _status = null;
                        });
                      }
                    : widget.onAddLead,
              );
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              CrmSectionLabel('${page.total} ${page.total == 1 ? 'lead' : 'leads'}'),
              for (final l in page.items) LeadTile(lead: l, onTap: () => widget.onOpenLead(l)),
              if (page.total > page.items.length)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Showing ${page.items.length} of ${page.total}. Search or filter to find others.',
                      textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.textMuted)),
                ),
            ]);
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Follow-ups
// ---------------------------------------------------------------------------------------------

const _followUpFilters = <(String, String)>[
  ('pending', 'Pending'),
  ('completed', 'Done'),
  ('missed', 'Missed'),
  ('cancelled', 'Cancelled'),
  ('all', 'All'),
];

class _FollowUpsTab extends ConsumerStatefulWidget {
  const _FollowUpsTab({required this.onAdd});
  final VoidCallback onAdd;

  @override
  ConsumerState<_FollowUpsTab> createState() => _FollowUpsTabState();
}

class _FollowUpsTabState extends ConsumerState<_FollowUpsTab> with AutomaticKeepAliveClientMixin {
  String _filter = 'pending';
  final Set<String> _busy = {};

  @override
  bool get wantKeepAlive => true;

  Future<void> _setStatus(FollowUp f, String status) async {
    if (status == 'cancelled') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cancel this follow-up?'),
          content: Text('${followUpTypeLabel(f.type)} with ${f.leadName} will be marked as cancelled.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancel follow-up'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _busy.add(f.id));
    try {
      await ref.read(crmApiProvider).updateFollowUp(f.id, status);
      invalidateCrm(ref);
      if (mounted) {
        crmToast(context, switch (status) {
          'completed' => 'Marked done.',
          'missed' => 'Marked as missed.',
          _ => 'Follow-up cancelled.',
        });
      }
    } catch (e) {
      if (mounted) crmToast(context, crmError(e, 'Could not update the follow-up.'));
    } finally {
      if (mounted) setState(() => _busy.remove(f.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.palette;
    final data = ref.watch(crmFollowUpsProvider(_filter));

    return CrmScrollBody(
      onRefresh: () => ref.refresh(crmFollowUpsProvider(_filter).future),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (value, label) in _followUpFilters)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _filter == value,
                  showCheckmark: false,
                  selectedColor: p.primarySoft,
                  side: BorderSide(color: _filter == value ? AppColors.primary : p.border),
                  onSelected: (_) => setState(() => _filter = value),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        data.when(
          loading: () => const CrmListSkeleton(),
          error: (e, _) => RepsiErrorState(
            message: crmError(e, 'Could not load follow-ups.'),
            onRetry: () => ref.invalidate(crmFollowUpsProvider(_filter)),
          ),
          data: (items) {
            if (items.isEmpty) {
              return RepsiEmptyState(
                icon: LucideIcons.calendarCheck,
                title: _filter == 'pending' ? 'You\'re all caught up' : 'Nothing here',
                message: _filter == 'pending'
                    ? 'Schedule calls, visits and trials so no lead goes cold.'
                    : 'Follow-ups with this status will show up here.',
                actionLabel: 'Schedule follow-up',
                onAction: widget.onAdd,
              );
            }
            if (_filter != 'pending') {
              return Column(children: [for (final f in items) _FollowUpCard(f: f, busy: false)]);
            }
            final now = DateTime.now();
            final endOfToday = DateTime(now.year, now.month, now.day + 1);
            final overdue = items.where((f) => f.isOverdue).toList();
            final today = items
                .where((f) => !f.isOverdue && f.scheduledAt != null && f.scheduledAt!.isBefore(endOfToday))
                .toList();
            final later = items.where((f) => !overdue.contains(f) && !today.contains(f)).toList();
            Widget group(String title, List<FollowUp> list) => Column(children: [
                  CrmSectionLabel('$title · ${list.length}'),
                  for (final f in list)
                    _FollowUpCard(f: f, busy: _busy.contains(f.id), onStatus: (s) => _setStatus(f, s)),
                ]);
            return Column(children: [
              if (overdue.isNotEmpty) group('Overdue', overdue),
              if (today.isNotEmpty) group('Today', today),
              if (later.isNotEmpty) group('Upcoming', later),
            ]);
          },
        ),
      ],
    );
  }
}

class _FollowUpCard extends StatelessWidget {
  const _FollowUpCard({required this.f, required this.busy, this.onStatus});
  final FollowUp f;
  final bool busy;
  final ValueChanged<String>? onStatus;

  IconData get _icon => switch (f.type) {
        'call' => LucideIcons.phone,
        'whatsapp' => LucideIcons.messageCircle,
        'email' => LucideIcons.mail,
        'visit' => LucideIcons.mapPin,
        'trial' => LucideIcons.dumbbell,
        'renewal' => LucideIcons.refreshCw,
        _ => LucideIcons.calendar,
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pending = f.status == 'pending';
    final accent = f.isOverdue ? p.error : AppColors.primary;
    return RepsiCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
          child: Icon(_icon, size: 18, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.leadName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
            const SizedBox(height: 2),
            Text(
              '${followUpTypeLabel(f.type)} · ${f.scheduledAt == null ? 'No time set' : crmWhen.format(f.scheduledAt!)}',
              style: AppTypography.caption.copyWith(
                  color: f.isOverdue ? p.error : p.textMuted, fontWeight: f.isOverdue ? FontWeight.w600 : null),
            ),
            if (f.notes?.isNotEmpty == true) ...[
              const SizedBox(height: 4),
              Text(f.notes!,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
            ],
            if (!pending) ...[
              const SizedBox(height: 6),
              RepsiBadge(
                label: switch (f.status) {
                  'completed' => f.completedAt == null ? 'Done' : 'Done ${DateFormat('d MMM').format(f.completedAt!)}',
                  'missed' => 'Missed',
                  'cancelled' => 'Cancelled',
                  _ => f.status,
                },
                variant: switch (f.status) {
                  'completed' => RepsiBadgeVariant.success,
                  'missed' => RepsiBadgeVariant.error,
                  _ => RepsiBadgeVariant.neutral,
                },
              ),
            ],
          ]),
        ),
        if (f.leadPhone?.isNotEmpty == true && pending) ...[
          const SizedBox(width: 6),
          ContactButtons(phone: f.leadPhone!),
        ],
        if (pending && onStatus != null)
          busy
              ? const Padding(
                  padding: EdgeInsets.all(12), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
              : PopupMenuButton<String>(
                  tooltip: 'Update follow-up',
                  icon: Icon(Icons.more_vert, size: 20, color: p.textMuted),
                  onSelected: onStatus,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'completed', child: Text('Mark done')),
                    PopupMenuItem(value: 'missed', child: Text('Mark missed')),
                    PopupMenuItem(value: 'cancelled', child: Text('Cancel')),
                  ],
                ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// At risk
// ---------------------------------------------------------------------------------------------

class _AtRiskTab extends ConsumerStatefulWidget {
  const _AtRiskTab();

  @override
  ConsumerState<_AtRiskTab> createState() => _AtRiskTabState();
}

class _AtRiskTabState extends ConsumerState<_AtRiskTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.palette;
    final data = ref.watch(crmAtRiskProvider);
    return CrmScrollBody(
      bottomPadding: 32,
      onRefresh: () => ref.refresh(crmAtRiskProvider.future),
      children: [
        Text('Active members who haven\'t checked in for a week or more. A quick call often brings them back.',
            style: AppTypography.bodySmall.copyWith(color: p.textMuted)),
        const SizedBox(height: 12),
        data.when(
          loading: () => const CrmListSkeleton(),
          error: (e, _) => RepsiErrorState(
            message: crmError(e, 'Could not load members at risk.'),
            onRetry: () => ref.invalidate(crmAtRiskProvider),
          ),
          data: (items) {
            if (items.isEmpty) {
              return RepsiEmptyState(
                icon: LucideIcons.heartHandshake,
                title: 'Nobody at risk',
                message: 'Every active member has visited in the last 7 days.',
                actionLabel: 'Refresh',
                onAction: () => ref.invalidate(crmAtRiskProvider),
              );
            }
            final sorted = [...items]..sort((a, b) => b.daysInactive.compareTo(a.daysInactive));
            int count(String level) => items.where((m) => m.riskLevel == level).length;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                RepsiBadge(label: 'High risk ${count('High Risk')}', variant: RepsiBadgeVariant.error),
                RepsiBadge(label: 'At risk ${count('At Risk')}', variant: RepsiBadgeVariant.warning),
                RepsiBadge(label: 'Attention ${count('Attention')}', variant: RepsiBadgeVariant.info),
              ]),
              const SizedBox(height: 12),
              for (final m in sorted) _AtRiskCard(m: m),
            ]);
          },
        ),
      ],
    );
  }
}

class _AtRiskCard extends StatelessWidget {
  const _AtRiskCard({required this.m});
  final AtRiskMember m;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (variant, color) = switch (m.riskLevel) {
      'High Risk' => (RepsiBadgeVariant.error, p.error),
      'At Risk' => (RepsiBadgeVariant.warning, p.warning),
      _ => (RepsiBadgeVariant.info, p.info),
    };
    return RepsiCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(children: [
        LeadAvatar(name: m.name, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
            const SizedBox(height: 2),
            Text(
              [
                '${m.daysInactive} days away',
                if (m.lastVisit != null) 'last: ${m.lastVisit}',
                if (m.currentPlan?.isNotEmpty == true) m.currentPlan!,
              ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: p.textMuted),
            ),
            const SizedBox(height: 6),
            RepsiBadge(label: m.riskLevel, variant: variant),
          ]),
        ),
        const SizedBox(width: 8),
        ContactButtons(phone: m.phone),
      ]),
    );
  }
}
