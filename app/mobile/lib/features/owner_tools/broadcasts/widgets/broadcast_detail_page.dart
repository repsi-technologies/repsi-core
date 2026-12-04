import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../shared/widgets/repsi_badge.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../../shared/widgets/repsi_empty_state.dart';
import '../../../../shared/widgets/repsi_error_state.dart';
import '../data/broadcasts_api.dart';
import 'broadcast_widgets.dart';

/// One broadcast: message, real per-channel delivery counts and the delivery log from the API.
/// Queued deliveries can be pushed again with POST /broadcasts/{id}/dispatch.
class BroadcastDetailPage extends ConsumerStatefulWidget {
  const BroadcastDetailPage({super.key, required this.initial});
  final Broadcast initial;

  @override
  ConsumerState<BroadcastDetailPage> createState() => _BroadcastDetailPageState();
}

class _BroadcastDetailPageState extends ConsumerState<BroadcastDetailPage> {
  String? _status;
  bool _retrying = false;

  String get _id => widget.initial.id;

  Future<void> _refresh() async {
    ref.invalidate(broadcastDeliveriesProvider);
    ref.invalidate(broadcastsProvider);
    await ref.refresh(broadcastProvider(_id).future).then((_) {}, onError: (_) {});
  }

  Future<void> _retry(Broadcast b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Send ${b.queued} queued ${b.queued == 1 ? 'message' : 'messages'} now?'),
        content: const Text('Use this after setting up email or WhatsApp, or if sending stopped part-way. '
            'Messages that were already sent are not sent again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send queued'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _retrying = true);
    try {
      final updated = await ref.read(broadcastsApiProvider).retry(b.id);
      if (!mounted) return;
      bcToast(context, 'Now: ${updated.sent} sent, ${updated.failed} failed, ${updated.queued} still queued.');
      ref.invalidate(broadcastProvider(_id));
      ref.invalidate(broadcastDeliveriesProvider);
      ref.invalidate(broadcastsProvider);
    } catch (e) {
      if (mounted) bcToast(context, bcError(e, 'Could not retry delivery.'));
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final async = ref.watch(broadcastProvider(_id));
    final b = async.valueOrNull ?? widget.initial;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Broadcast', style: AppTypography.heading.copyWith(color: p.text)),
        actions: [
          IconButton(tooltip: 'Refresh', icon: const Icon(LucideIcons.refreshCw, size: 20), onPressed: _refresh),
        ],
      ),
      body: BcScrollBody(
        bottomPadding: 32,
        onRefresh: _refresh,
        children: [
          if (async.hasError && !async.isLoading) ...[
            BcNotice(kind: 'error', message: bcError(async.error!, 'Could not refresh this broadcast.')),
            const SizedBox(height: 12),
          ],
          Text(b.title, style: AppTypography.heading.copyWith(color: p.text)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            BroadcastStatusBadge(status: b.status),
            Text(
              [
                segmentLabel(b.segment) + (b.days != null ? ' (${b.days} days)' : ''),
                '${b.recipientCount} recipients',
                if (b.createdAt != null) bcWhen.format(b.createdAt!),
              ].join(' · '),
              style: AppTypography.caption.copyWith(color: p.textMuted),
            ),
          ]),
          const SizedBox(height: 14),
          RepsiCard(
            padding: const EdgeInsets.all(14),
            child: Text(b.message, style: AppTypography.body.copyWith(color: p.textSecondary)),
          ),
          const BcSectionLabel('Delivery'),
          _StatsRow(b: b),
          if (b.queued > 0) ...[
            const SizedBox(height: 12),
            BcNotice(
              kind: 'warning',
              message: b.status == 'sending'
                  ? '${b.queued} still queued. Pull down to refresh.'
                  : '${b.queued} ${b.queued == 1 ? 'message is' : 'messages are'} still queued.',
              action: _retrying
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : TextButton(onPressed: () => _retry(b), child: const Text('Send now')),
            ),
          ],
          if ((b.summary['skipped_not_configured'] ?? 0) > 0) ...[
            const SizedBox(height: 12),
            const BcNotice(
              kind: 'warning',
              message: 'Some messages were skipped because email or WhatsApp is not set up for this gym yet.',
            ),
          ],
          if (b.byChannel.isNotEmpty) ...[
            const SizedBox(height: 12),
            RepsiCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(children: [
                for (final e in b.byChannel.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(channelIcon(e.key), size: 16, color: p.textMuted),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 76,
                        child: Text(channelLabel(e.key),
                            style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                      ),
                      Expanded(child: DeliverySummaryChips(summary: e.value)),
                    ]),
                  ),
              ]),
            ),
          ],
          BcSectionLabel('Recipients'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final s in <String?>[null, ...b.summary.keys.where((k) => (b.summary[k] ?? 0) > 0)])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(s == null ? 'All' : deliveryStatusLabelShort(s)),
                    selected: _status == s,
                    showCheckmark: false,
                    selectedColor: p.primarySoft,
                    side: BorderSide(color: _status == s ? AppColors.primary : p.border),
                    onSelected: (_) => setState(() => _status = s),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          _DeliveryList(id: _id, status: _status),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.b});
  final Broadcast b;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget tile(String label, int n, Color color) => Expanded(
          child: RepsiCard(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Column(children: [
              Text('$n', style: AppTypography.headingMedium.copyWith(color: color, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted)),
            ]),
          ),
        );
    return Row(children: [
      tile('Sent', b.sent, p.success),
      const SizedBox(width: 8),
      tile('Queued', b.queued, p.warningDark),
      const SizedBox(width: 8),
      tile('Failed', b.failed, p.error),
      const SizedBox(width: 8),
      tile('Skipped', b.skipped, p.textSecondary),
    ]);
  }
}

class _DeliveryList extends ConsumerWidget {
  const _DeliveryList({required this.id, required this.status});
  final String id;
  final String? status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final key = (id: id, status: status);
    return ref.watch(broadcastDeliveriesProvider(key)).when(
          loading: () => const BcListSkeleton(rows: 4, height: 60),
          error: (e, _) => RepsiErrorState(
            message: bcError(e, 'Could not load deliveries.'),
            onRetry: () => ref.invalidate(broadcastDeliveriesProvider(key)),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const RepsiEmptyState(
                icon: LucideIcons.inbox,
                title: 'No deliveries',
                message: 'Nothing with this status for this broadcast.',
              );
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              RepsiCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (var i = 0; i < page.items.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.borderLight),
                    _DeliveryRow(d: page.items[i]),
                  ],
                ]),
              ),
              if (page.total > page.items.length)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Showing ${page.items.length} of ${page.total}. Filter by status to see others.',
                      textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.textMuted)),
                ),
            ]);
          },
        );
  }
}

class _DeliveryRow extends StatelessWidget {
  const _DeliveryRow({required this.d});
  final Delivery d;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(channelIcon(d.channel), size: 16, color: p.textMuted),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.recipientName?.isNotEmpty == true ? d.recipientName! : 'Recipient',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
            Text(
              [
                channelLabel(d.channel),
                if (d.destination?.isNotEmpty == true) d.destination!,
                if (d.attempts > 1) '${d.attempts} attempts',
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: p.textMuted),
            ),
            if (d.error?.isNotEmpty == true)
              Text(d.error!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.error)),
          ]),
        ),
        const SizedBox(width: 8),
        RepsiBadge(label: deliveryStatusLabel(d.status), variant: deliveryVariant(d.status), showDot: false),
      ]),
    );
  }
}
