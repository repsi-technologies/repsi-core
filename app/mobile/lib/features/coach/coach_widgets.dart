import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/dash_widgets.dart';
import '../../shared/widgets/repsi_avatar.dart';
import '../../shared/widgets/repsi_button.dart';
import '../owner_tools/finance_tools/owner_tools_common.dart' show showSnack;
import 'coach_api.dart';

/// Opens the trainer's own WhatsApp with [text] ready to send; nothing is sent from here.
Future<void> openWhatsApp(BuildContext context, String? phone, String text) async {
  final clean = (phone ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
  if (clean.isEmpty) return showSnack(context, context.l10n.coachNoPhone);
  var digits = clean.replaceAll('+', '');
  if (!clean.startsWith('+') && digits.length == 10) digits = '91$digits';
  await openLink(context, 'https://wa.me/$digits?text=${Uri.encodeComponent(text)}');
}

Future<void> openLink(BuildContext context, String link) async {
  final uri = Uri.tryParse(link);
  // Links come from people: only ever open a web page, never another kind of address.
  final ok = uri != null && uri.scheme == 'https' &&
      await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) showSnack(context, context.l10n.coachCantOpenLink, error: true);
}

/// "Join video call", from 15 minutes before the start. Before that it says when it opens.
class JoinCallButton extends StatefulWidget {
  final CoachSession session;
  const JoinCallButton({super.key, required this.session});

  @override
  State<JoinCallButton> createState() => _JoinCallButtonState();
}

class _JoinCallButtonState extends State<JoinCallButton> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session, now = DateTime.now();
    if (!s.online || !s.scheduled || now.isAfter(s.endsAt)) return const SizedBox.shrink();
    if (!s.canJoin(now)) {
      return Text(context.l10n.coachJoinOpens,
          style: AppTypography.caption.copyWith(color: context.palette.textSecondary));
    }
    return RepsiButton(
      text: context.l10n.coachJoinCall,
      isFullWidth: true,
      leadingIcon: const Icon(LucideIcons.video, size: 18),
      onPressed: () => openLink(context, s.meetingLink!),
    );
  }
}

String sessionTime(CoachSession s) => DateFormat.jm(L10n.localeName).format(s.startsAt);

(String, Color, Color) sessionStatus(BuildContext context, String status) {
  final l = context.l10n, p = context.palette;
  return switch (status) {
    'COMPLETED' => (l.sessionCompleted, p.successDark, p.successSoft),
    'CANCELLED' => (l.sessionCancelled, p.textSecondary, p.surfaceSecondary),
    'NO_SHOW' => (l.sessionNoShow, p.errorDark, p.errorSoft),
    _ => (l.sessionScheduled, p.primaryDark, p.primarySoft),
  };
}

/// A session in a list: time, who with, how, and what can be done with it.
class CoachSessionCard extends StatelessWidget {
  final CoachSession session;
  final String who;
  final Map<String, VoidCallback> menu;
  final VoidCallback? onTap;
  const CoachSessionCard({super.key, required this.session, required this.who, this.menu = const {}, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette, l = context.l10n, s = session;
    final (label, fg, bg) = sessionStatus(context, s.status);
    return DashCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sessionTime(s), style: AppTypography.sectionHeading.copyWith(color: p.text)),
            Text(l.unitMinutes(s.minutes), style: AppTypography.caption.copyWith(color: p.textSecondary)),
          ]),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(who, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w700)),
              Text(s.title, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(s.online ? LucideIcons.video : LucideIcons.mapPin, size: 14, color: p.textSecondary),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(s.online ? l.coachOnline : (s.location ?? l.coachInPerson),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                  ),
                ]),
                if (!s.scheduled)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
                    child: Text(label, style: AppTypography.caption.copyWith(color: fg, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ]),
          ),
          if (menu.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: l.coachSessionOptions,
              icon: Icon(LucideIcons.ellipsisVertical, size: 20, color: p.textSecondary),
              onSelected: (k) => menu[k]!(),
              itemBuilder: (_) => [for (final k in menu.keys) PopupMenuItem(value: k, child: Text(k))],
            ),
        ]),
        if (s.online && s.scheduled && DateTime.now().isBefore(s.endsAt)) ...[const SizedBox(height: 12), JoinCallButton(session: s)],
      ]),
    );
  }
}

/// One line in "Needs you today": who, why, and the one thing to do about it.
class NeedsYouRow extends StatelessWidget {
  final String name;
  final String reason;
  final String action;
  final VoidCallback onAction;
  final VoidCallback? onTap;
  final IconData? icon;
  const NeedsYouRow({super.key, required this.name, required this.reason, required this.action, required this.onAction, this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(children: [
          if (icon != null)
            CircleAvatar(radius: 20, backgroundColor: AppColors.tealSoft, child: Icon(icon, size: 20, color: AppColors.ink))
          else
            RepsiAvatar(name: name, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w700)),
              Text(reason, style: AppTypography.caption.copyWith(color: p.textSecondary)),
            ]),
          ),
          TextButton(onPressed: onAction, child: Text(action)),
        ]),
      ),
    );
  }
}
