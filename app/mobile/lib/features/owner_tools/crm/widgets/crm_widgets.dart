import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../core/api/api_error.dart';
import '../../../../shared/widgets/repsi_badge.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../../shared/widgets/repsi_skeleton.dart';
import '../data/crm_api.dart';
import '../../../../app/theme/app_spacing.dart';

final crmMoney = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final crmWhen = DateFormat('d MMM, h:mm a');

String crmError(Object e, String fallback) => e is ApiError ? e.message : fallback;

void crmToast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

/// Reload every CRM list after a change (a lead change moves counts on every tab).
void invalidateCrm(WidgetRef ref) {
  ref.invalidate(crmDashboardProvider);
  ref.invalidate(crmPipelineProvider);
  ref.invalidate(crmLeadsProvider);
  ref.invalidate(crmFollowUpsProvider);
  ref.invalidate(crmOpenLeadsProvider);
  ref.invalidate(crmAtRiskProvider);
}

/// Opens the dialer or WhatsApp chat for [phone]. Ten-digit numbers are treated as Indian
/// mobiles for WhatsApp (wa.me needs the country code); numbers with a code are used as they are.
Future<void> openContact(BuildContext context, String phone, {required bool whatsapp}) async {
  final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (clean.isEmpty) {
    crmToast(context, 'No phone number saved.');
    return;
  }
  var digits = clean.replaceAll('+', '');
  if (whatsapp && !clean.startsWith('+') && digits.length == 10) digits = '91$digits';
  final uri = whatsapp ? Uri.parse('https://wa.me/$digits') : Uri(scheme: 'tel', path: clean);
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) crmToast(context, whatsapp ? 'Could not open WhatsApp.' : 'Could not start a call.');
}

RepsiBadgeVariant stageVariant(String status) => switch (status) {
      'new' => RepsiBadgeVariant.info,
      'contacted' || 'visit_scheduled' => RepsiBadgeVariant.frozen,
      'trial' || 'negotiation' => RepsiBadgeVariant.warning,
      'converted' => RepsiBadgeVariant.success,
      'lost' => RepsiBadgeVariant.error,
      _ => RepsiBadgeVariant.neutral,
    };

Color priorityColor(BuildContext context, String p) => switch (p) {
      'urgent' => context.palette.error,
      'high' => AppColors.primary,
      'medium' => context.palette.warning,
      _ => context.palette.textMuted,
    };

/// Centred column capped at ~900 px so tablets and desktop windows don't stretch rows edge to edge.
class CrmConstrained extends StatelessWidget {
  const CrmConstrained({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900), child: child),
      );
}

/// Round call / WhatsApp buttons shown on lead, follow-up and at-risk rows.
class ContactButtons extends StatelessWidget {
  const ContactButtons({super.key, required this.phone});
  final String phone;

  @override
  Widget build(BuildContext context) {
    if (phone.trim().isEmpty) return const SizedBox.shrink();
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _RoundAction(
        icon: LucideIcons.phone,
        tooltip: 'Call',
        color: context.palette.info,
        onTap: () => openContact(context, phone, whatsapp: false),
      ),
      const SizedBox(width: 6),
      _RoundAction(
        icon: LucideIcons.messageCircle,
        tooltip: 'WhatsApp',
        color: AppColors.whatsapp,
        onTap: () => openContact(context, phone, whatsapp: true),
      ),
    ]);
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.tooltip, required this.color, required this.onTap});
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: color.withValues(alpha: 0.12),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 17, color: color)),
          ),
        ),
      );
}

/// Name initials in a soft circle.
class LeadAvatar extends StatelessWidget {
  const LeadAvatar({super.key, required this.name, this.color});
  final String name;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty ? '?' : parts.take(2).map((p) => p[0].toUpperCase()).join();
    final c = color ?? AppColors.primary;
    return CircleAvatar(
      radius: 20,
      backgroundColor: c.withValues(alpha: 0.14),
      child: Text(initials, style: AppTypography.labelLarge.copyWith(color: c, fontWeight: FontWeight.w700)),
    );
  }
}

/// One lead as a card row: avatar, name, stage, source/value, contact buttons.
class LeadTile extends StatelessWidget {
  const LeadTile({super.key, required this.lead, required this.onTap, this.showStage = true});
  final Lead lead;
  final VoidCallback onTap;
  final bool showStage;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final meta = [
      lead.source,
      if (lead.expectedValue > 0) crmMoney.format(lead.expectedValue),
      if (lead.interestedPlan?.isNotEmpty == true) lead.interestedPlan!,
    ].join(' · ');
    return RepsiCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: onTap,
      child: Row(children: [
        LeadAvatar(name: lead.name, color: priorityColor(context, lead.priority)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lead.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
            const SizedBox(height: 2),
            Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted)),
            if (showStage || lead.nextFollowUpAt != null) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (showStage) RepsiBadge(label: stageLabel(lead.status), variant: stageVariant(lead.status)),
                if (lead.nextFollowUpAt != null && lead.isOpen)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(LucideIcons.alarmClock, size: 12, color: p.textMuted),
                    const SizedBox(width: 3),
                    Text(crmWhen.format(lead.nextFollowUpAt!), style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11)),
                  ]),
              ]),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        ContactButtons(phone: lead.phone),
      ]),
    );
  }
}

/// List placeholder while a tab loads.
class CrmListSkeleton extends StatelessWidget {
  const CrmListSkeleton({super.key, this.rows = 6});
  final int rows;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: RepsiSkeleton(height: 76, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
          ),
      ]);
}

/// Small uppercase label above a group of rows.
class CrmSectionLabel extends StatelessWidget {
  const CrmSectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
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

/// Scrollable body used by every tab so pull-to-refresh works even when the list is short or empty.
class CrmScrollBody extends StatelessWidget {
  const CrmScrollBody({super.key, required this.onRefresh, required this.children, this.bottomPadding = 96});
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        color: AppColors.primary,
        onRefresh: onRefresh,
        child: CrmConstrained(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPadding),
            children: children,
          ),
        ),
      );
}
