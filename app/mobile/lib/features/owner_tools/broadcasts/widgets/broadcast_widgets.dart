import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../core/api/api_error.dart';
import '../../../../shared/widgets/repsi_badge.dart';
import '../../../../shared/widgets/repsi_skeleton.dart';
import '../../../../app/theme/app_spacing.dart';

final bcWhen = DateFormat('d MMM yyyy, h:mm a');

String bcError(Object e, String fallback) => e is ApiError ? e.message : fallback;

void bcToast(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));

IconData channelIcon(String c) => switch (c) {
      'email' => LucideIcons.mail,
      'whatsapp' => LucideIcons.messageCircle,
      _ => LucideIcons.bell,
    };

RepsiBadgeVariant deliveryVariant(String s) => switch (s) {
      'sent' => RepsiBadgeVariant.success,
      'failed' => RepsiBadgeVariant.error,
      'queued' => RepsiBadgeVariant.warning,
      _ => RepsiBadgeVariant.neutral,
    };

/// Broadcast status as the server reports it.
class BroadcastStatusBadge extends StatelessWidget {
  const BroadcastStatusBadge({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) => switch (status) {
        'completed' => const RepsiBadge(label: 'Completed', variant: RepsiBadgeVariant.success),
        'completed_with_errors' => const RepsiBadge(label: 'Completed with errors', variant: RepsiBadgeVariant.error),
        'sending' => const RepsiBadge(label: 'Sending', variant: RepsiBadgeVariant.warning),
        _ => RepsiBadge(label: status.replaceAll('_', ' ')),
      };
}

/// Centred column capped at ~900 px for tablets and desktop windows.
class BcConstrained extends StatelessWidget {
  const BcConstrained({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900), child: child),
      );
}

class BcScrollBody extends StatelessWidget {
  const BcScrollBody({super.key, required this.onRefresh, required this.children, this.bottomPadding = 96});
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        color: AppColors.primary,
        onRefresh: onRefresh,
        child: BcConstrained(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPadding),
            children: children,
          ),
        ),
      );
}

class BcListSkeleton extends StatelessWidget {
  const BcListSkeleton({super.key, this.rows = 5, this.height = 96});
  final int rows;
  final double height;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: RepsiSkeleton(height: height, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
          ),
      ]);
}

class BcSectionLabel extends StatelessWidget {
  const BcSectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
        child: Row(children: [
          Expanded(
            child: Text(text.toUpperCase(),
                style: AppTypography.caption.copyWith(
                    color: context.palette.textMuted, fontWeight: FontWeight.w700, letterSpacing: 0.8, fontSize: 11)),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Inline notice box (info / warning / error) used inside forms and detail pages.
class BcNotice extends StatelessWidget {
  const BcNotice({super.key, required this.message, this.kind = 'info', this.action});
  final String message;
  final String kind;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg, icon) = switch (kind) {
      'error' => (p.errorSoft, p.error, LucideIcons.circleAlert),
      'warning' => (p.warningSoft, p.warningDark, LucideIcons.triangleAlert),
      'success' => (p.successSoft, p.successDark, LucideIcons.circleCheck),
      _ => (p.surfaceSubtle, p.textSecondary, LucideIcons.info),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
      child: Row(children: [
        Icon(icon, size: 16, color: fg),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: AppTypography.bodySmall.copyWith(color: fg))),
        if (action != null) ...[const SizedBox(width: 8), action!],
      ]),
    );
  }
}

/// Per-status delivery counts from the server's summary map.
class DeliverySummaryChips extends StatelessWidget {
  const DeliverySummaryChips({super.key, required this.summary});
  final Map<String, int> summary;

  @override
  Widget build(BuildContext context) {
    final entries = summary.entries.where((e) => e.value > 0).toList();
    if (entries.isEmpty) {
      return Text('No deliveries', style: AppTypography.caption.copyWith(color: context.palette.textMuted));
    }
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final e in entries)
        RepsiBadge(label: '${deliveryStatusLabelShort(e.key)} ${e.value}', variant: deliveryVariant(e.key), showDot: false),
    ]);
  }
}

String deliveryStatusLabelShort(String s) => switch (s) {
      'queued' => 'Queued',
      'sent' => 'Sent',
      'failed' => 'Failed',
      'skipped_not_configured' => 'Not configured',
      'skipped_opt_out' => 'Opted out',
      'skipped_no_contact' => 'No contact',
      'skipped_no_consent' => 'No consent',
      _ => s.replaceAll('_', ' '),
    };
