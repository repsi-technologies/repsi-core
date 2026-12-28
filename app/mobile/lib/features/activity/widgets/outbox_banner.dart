import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../personal/providers/personal_provider.dart';
import '../data/activity_outbox.dart';
import '../providers/activity_providers.dart';
import '../../../app/theme/app_spacing.dart';

/// "2 activities waiting to upload" / "1 activity not uploaded". Retries on open and on tap.
/// Renders nothing when the outbox is empty.
class OutboxBanner extends ConsumerStatefulWidget {
  const OutboxBanner({super.key});

  @override
  ConsumerState<OutboxBanner> createState() => _OutboxBannerState();
}

class _OutboxBannerState extends ConsumerState<OutboxBanner> {
  List<OutboxItem> _pending = const [];
  List<OutboxItem> _failed = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _retry());
  }

  Future<void> _retry() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final outbox = await ref.read(activityOutboxProvider.future);
      final uploaded = await outbox.flush();
      final pending = await outbox.pending();
      final failed = await outbox.failed();
      if (!mounted) return;
      setState(() {
        _pending = pending;
        _failed = failed;
      });
      if (uploaded > 0) ref.read(personalFitnessProvider.notifier).refreshAll();
    } catch (_) {
      // storage unavailable: nothing to show
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showFailed() async {
    final outbox = await ref.read(activityOutboxProvider.future);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text('Not uploaded', style: AppTypography.sectionHeading),
            const SizedBox(height: 4),
            Text('The server refused these activities. They are kept on this phone until you discard them.',
                style: AppTypography.caption.copyWith(color: ctx.palette.textSecondary)),
            const SizedBox(height: 12),
            for (final item in _failed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.payload['title']?.toString() ?? 'Activity'),
                subtitle: Text(item.error ?? 'Unknown error'),
                trailing: Wrap(spacing: 4, children: [
                  TextButton(
                    onPressed: () async {
                      await outbox.retryFailed(item.clientRef);
                      if (ctx.mounted) Navigator.pop(ctx);
                      _retry();
                    },
                    child: const Text('Retry'),
                  ),
                  TextButton(
                    onPressed: () async {
                      await outbox.discardFailed(item.clientRef);
                      if (ctx.mounted) Navigator.pop(ctx);
                      _retry();
                    },
                    child: const Text('Discard'),
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_pending.isEmpty && _failed.isEmpty) return const SizedBox.shrink();
    final palette = context.palette;
    final pendingText = _pending.isEmpty
        ? null
        : '${_pending.length} ${_pending.length == 1 ? 'activity' : 'activities'} waiting to upload';
    final failedText = _failed.isEmpty ? null : '${_failed.length} not uploaded';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: palette.warningSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          onTap: _failed.isNotEmpty ? _showFailed : _retry,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(LucideIcons.cloudUpload, size: 18, color: palette.warningDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    [pendingText, failedText].whereType<String>().join(' · '),
                    style: AppTypography.body.copyWith(fontSize: 14, color: palette.warningDark, fontWeight: FontWeight.w600),
                  ),
                ),
                if (_busy)
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Text(_failed.isNotEmpty ? 'View' : 'Retry', style: AppTypography.caption.copyWith(color: palette.warningDark, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
