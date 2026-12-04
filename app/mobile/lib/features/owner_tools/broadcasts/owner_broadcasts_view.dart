import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import 'data/broadcasts_api.dart';
import 'widgets/broadcast_detail_page.dart';
import 'widgets/broadcast_widgets.dart';
import 'widgets/compose_broadcast_page.dart';
import 'widgets/template_sheet.dart';

/// Member broadcasts for owners/managers: send history with real delivery status, and message
/// templates. Mirrors app/web/features/communications/broadcast-center.tsx.
class OwnerBroadcastsView extends ConsumerStatefulWidget {
  const OwnerBroadcastsView({super.key});

  @override
  ConsumerState<OwnerBroadcastsView> createState() => _OwnerBroadcastsViewState();
}

class _OwnerBroadcastsViewState extends ConsumerState<OwnerBroadcastsView> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)..addListener(_onTab);

  void _onTab() {
    if (!_tabs.indexIsChanging) setState(() {});
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _compose() async {
    final b = await Navigator.of(context).push<Broadcast>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ComposeBroadcastPage()),
    );
    if (b == null || !mounted) return;
    ref.invalidate(broadcastsProvider);
    // Report what the server says happened, not an assumed success.
    bcToast(
      context,
      b.status == 'sending'
          ? 'Sending to ${b.recipientCount} recipients. Delivery status updates below.'
          : 'Broadcast ${b.status == 'completed' ? 'completed' : 'finished with errors'}: '
              '${b.sent} sent, ${b.failed} failed, ${b.skipped} skipped.',
    );
    _open(b);
  }

  void _open(Broadcast b) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BroadcastDetailPage(initial: b)));

  Future<void> _editTemplate([MessageTemplate? t]) async {
    final saved = await showTemplateSheet(context, template: t);
    if (saved == true && mounted) {
      ref.invalidate(messageTemplatesProvider);
      bcToast(context, t == null ? 'Template saved.' : 'Template updated.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Broadcasts', style: AppTypography.heading.copyWith(color: p.text)),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.primary,
          unselectedLabelColor: p.textMuted,
          indicatorColor: AppColors.primary,
          dividerColor: p.border,
          labelStyle: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w700),
          unselectedLabelStyle: AppTypography.labelLarge,
          tabs: const [Tab(text: 'Sent'), Tab(text: 'Templates')],
        ),
      ),
      floatingActionButton: _tabs.index == 0
          ? FloatingActionButton.extended(
              heroTag: 'broadcast-fab',
              onPressed: _compose,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(LucideIcons.send, size: 20),
              label: const Text('New broadcast'),
            )
          : FloatingActionButton.extended(
              heroTag: 'broadcast-fab',
              onPressed: _editTemplate,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(LucideIcons.filePlus, size: 20),
              label: const Text('New template'),
            ),
      body: TabBarView(controller: _tabs, children: [
        _HistoryTab(onCompose: _compose, onOpen: _open),
        _TemplatesTab(onEdit: _editTemplate),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Sent
// ---------------------------------------------------------------------------------------------

class _HistoryTab extends ConsumerWidget {
  const _HistoryTab({required this.onCompose, required this.onOpen});
  final VoidCallback onCompose;
  final ValueChanged<Broadcast> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final data = ref.watch(broadcastsProvider);
    return BcScrollBody(
      onRefresh: () => ref.refresh(broadcastsProvider.future),
      children: [
        data.when(
          loading: () => const BcListSkeleton(),
          error: (e, _) => RepsiErrorState(
            message: bcError(e, 'Could not load broadcasts.'),
            onRetry: () => ref.invalidate(broadcastsProvider),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return RepsiEmptyState(
                icon: LucideIcons.megaphone,
                title: 'No broadcasts yet',
                message: 'Tell members about holidays, offers or new classes in the app, by email or on WhatsApp.',
                actionLabel: 'Send your first broadcast',
                onAction: onCompose,
              );
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final b in page.items) _BroadcastCard(b: b, onTap: () => onOpen(b)),
              if (page.total > page.items.length)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Showing the latest ${page.items.length} of ${page.total}.',
                      textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.textMuted)),
                ),
            ]);
          },
        ),
      ],
    );
  }
}

class _BroadcastCard extends StatelessWidget {
  const _BroadcastCard({required this.b, required this.onTap});
  final Broadcast b;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RepsiCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(b.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
          ),
          const SizedBox(width: 8),
          BroadcastStatusBadge(status: b.status),
        ]),
        const SizedBox(height: 4),
        Text(b.message, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.bodySmall.copyWith(color: p.textMuted)),
        const SizedBox(height: 10),
        Row(children: [
          for (final c in b.channels) ...[
            Icon(channelIcon(c), size: 14, color: p.textSecondary),
            const SizedBox(width: 4),
          ],
          const SizedBox(width: 2),
          Expanded(
            child: Text(
              [
                segmentLabel(b.segment),
                '${b.recipientCount} recipients',
                if (b.createdAt != null) bcWhen.format(b.createdAt!),
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: p.textMuted),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        DeliverySummaryChips(summary: b.summary),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Templates
// ---------------------------------------------------------------------------------------------

class _TemplatesTab extends ConsumerStatefulWidget {
  const _TemplatesTab({required this.onEdit});
  final Future<void> Function([MessageTemplate?]) onEdit;

  @override
  ConsumerState<_TemplatesTab> createState() => _TemplatesTabState();
}

class _TemplatesTabState extends ConsumerState<_TemplatesTab> with AutomaticKeepAliveClientMixin {
  bool _showInactive = false;

  @override
  bool get wantKeepAlive => true;

  Future<void> _setActive(MessageTemplate t, bool active) async {
    if (!active) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Turn off "${t.name}"?'),
          content: const Text('It disappears from the template picker. Past broadcasts are not affected, '
              'and you can turn it back on later.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Turn off'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      await ref.read(broadcastsApiProvider).updateTemplate(t.id, {'is_active': active});
      if (mounted) bcToast(context, active ? 'Template turned on.' : 'Template turned off.');
    } catch (e) {
      if (mounted) bcToast(context, bcError(e, 'Could not update the template.'));
    }
    ref.invalidate(messageTemplatesProvider);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.palette;
    final data = ref.watch(messageTemplatesProvider(_showInactive));
    return BcScrollBody(
      onRefresh: () => ref.refresh(messageTemplatesProvider(_showInactive).future),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: const Text('Show turned-off templates'),
            selected: _showInactive,
            selectedColor: p.primarySoft,
            side: BorderSide(color: _showInactive ? AppColors.primary : p.border),
            onSelected: (v) => setState(() => _showInactive = v),
          ),
        ),
        const SizedBox(height: 12),
        data.when(
          loading: () => const BcListSkeleton(rows: 4, height: 88),
          error: (e, _) => RepsiErrorState(
            message: bcError(e, 'Could not load templates.'),
            onRetry: () => ref.invalidate(messageTemplatesProvider(_showInactive)),
          ),
          data: (items) {
            if (items.isEmpty) {
              return RepsiEmptyState(
                icon: LucideIcons.fileText,
                title: 'No templates yet',
                message: 'Save messages you send often. WhatsApp broadcasts need an approved template.',
                actionLabel: 'Create a template',
                onAction: () => widget.onEdit(),
              );
            }
            return Column(children: [
              for (final t in items)
                _TemplateCard(t: t, onEdit: () => widget.onEdit(t), onSetActive: (v) => _setActive(t, v)),
            ]);
          },
        ),
      ],
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.t, required this.onEdit, required this.onSetActive});
  final MessageTemplate t;
  final VoidCallback onEdit;
  final ValueChanged<bool> onSetActive;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Opacity(
      opacity: t.isActive ? 1 : 0.65,
      child: RepsiCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        onTap: onEdit,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(channelIcon(t.channel), size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
              const SizedBox(height: 2),
              Text(t.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.bodySmall.copyWith(color: p.textMuted)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                RepsiBadge(label: channelLabel(t.channel), variant: RepsiBadgeVariant.info, showDot: false),
                RepsiBadge(label: '${t.category[0].toUpperCase()}${t.category.substring(1)}', showDot: false),
                RepsiBadge(label: t.language.toUpperCase(), showDot: false),
                if (!t.isActive) const RepsiBadge(label: 'Off', variant: RepsiBadgeVariant.cancelled, showDot: false),
                if (t.channel == 'whatsapp' && (t.providerTemplateName ?? '').isNotEmpty)
                  RepsiBadge(label: t.providerTemplateName!, variant: RepsiBadgeVariant.success, showDot: false),
              ]),
            ]),
          ),
          PopupMenuButton<String>(
            tooltip: 'Template actions',
            icon: Icon(Icons.more_vert, size: 20, color: p.textMuted),
            onSelected: (v) => v == 'edit' ? onEdit() : onSetActive(v == 'on'),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              if (t.isActive) const PopupMenuItem(value: 'off', child: Text('Turn off')),
              if (!t.isActive) const PopupMenuItem(value: 'on', child: Text('Turn on')),
            ],
          ),
        ]),
      ),
    );
  }
}
