import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/models/member_model.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_search_field.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_status_badge.dart';
import '../../members/providers/member_provider.dart';
import '../../../app/theme/app_spacing.dart';

/// Shared building blocks for the owner tools screens (trainers, classes).

String ownerErrorText(Object e, String fallback) => e is ApiError && e.message.isNotEmpty ? e.message : fallback;

void showOwnerSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? AppColors.error : null,
    ));
}

/// List padding that keeps content at most [maxWidth] wide and centered on wide screens.
EdgeInsets ownerListPadding(BuildContext context, {double maxWidth = 900, double bottom = 96}) {
  final width = MediaQuery.sizeOf(context).width;
  final side = width > maxWidth + 40 ? (width - maxWidth) / 2 : 16.0;
  return EdgeInsets.fromLTRB(side, 8, side, bottom);
}

class OwnerSectionHeader extends StatelessWidget {
  const OwnerSectionHeader({super.key, required this.title, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppTypography.sectionHeading.copyWith(color: p.text)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle!, style: AppTypography.caption.copyWith(color: p.textMuted)),
              ),
          ]),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

enum OwnerTone { success, warning, error, info, neutral }

/// Small rounded status label that reads well in light and dark mode.
class OwnerPill extends StatelessWidget {
  const OwnerPill({super.key, required this.label, this.tone = OwnerTone.neutral, this.icon});
  final String label;
  final OwnerTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (tone) {
      OwnerTone.success => (p.successSoft, p.successDark),
      OwnerTone.warning => (p.warningSoft, p.warningDark),
      OwnerTone.error => (p.errorSoft, p.errorDark),
      OwnerTone.info => (p.infoSoft, p.info),
      OwnerTone.neutral => (p.surfaceSubtle, p.textMuted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 4)],
        Text(label, style: AppTypography.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
      ]),
    );
  }
}

/// Plain card surface matching the house style (surface + hairline border).
class OwnerCard extends StatelessWidget {
  const OwnerCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusLg), side: BorderSide(color: p.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Lays cards out one per row on phones and in a grid on wide screens.
class OwnerCardGrid extends StatelessWidget {
  const OwnerCardGrid({super.key, required this.children, this.minCardWidth = 340});
  final List<Widget> children;
  final double minCardWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final columns = (c.maxWidth / minCardWidth).floor().clamp(1, 3);
        const gap = 12.0;
        final width = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final w in children) SizedBox(width: width, child: w)],
        );
      });
}

/// Skeleton placeholder for a list of cards.
class OwnerListSkeleton extends StatelessWidget {
  const OwnerListSkeleton({super.key, this.count = 4, this.height = 120});
  final int count;
  final double height;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RepsiSkeleton(height: height, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
          ),
      ]);
}

/// Confirm dialog for destructive actions. Returns true when the user confirms.
Future<bool> confirmOwnerAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Scrollable body for a form inside [RepsiBottomSheet] that never grows past the screen,
/// even with the keyboard open.
class OwnerSheetBody extends StatelessWidget {
  const OwnerSheetBody({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final max = (mq.size.height * 0.85 - mq.viewInsets.bottom - 80).clamp(220.0, double.infinity);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: max),
      child: SingleChildScrollView(child: child),
    );
  }
}

/// Inline error message used inside forms.
class OwnerFormError extends StatelessWidget {
  const OwnerFormError(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.errorSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: p.error.withValues(alpha: 0.3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(LucideIcons.circleAlert, size: 16, color: p.errorDark),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: AppTypography.bodySmall.copyWith(color: p.errorDark))),
      ]),
    );
  }
}

/// Opens a searchable list of the gym's members and returns the one picked.
Future<MemberModel?> pickGymMember(BuildContext context, {String title = 'Choose a member'}) =>
    RepsiBottomSheet.show<MemberModel>(context: context, title: title, child: const _MemberPicker());

class _MemberPicker extends ConsumerStatefulWidget {
  const _MemberPicker();

  @override
  ConsumerState<_MemberPicker> createState() => _MemberPickerState();
}

class _MemberPickerState extends ConsumerState<_MemberPicker> {
  Timer? _debounce;
  String _query = '';
  late Future<List<MemberModel>> _future = _load();

  Future<List<MemberModel>> _load() =>
      ref.read(memberServiceProvider).getMembers(search: _query.isEmpty ? null : _query, limit: 50);

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _query = v.trim();
        _future = _load();
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mq = MediaQuery.of(context);
    final height = (mq.size.height * 0.7 - mq.viewInsets.bottom).clamp(260.0, 640.0);
    return SizedBox(
      height: height,
      child: Column(children: [
        RepsiSearchField(hintText: 'Search by name or phone', onChanged: _onSearch, onClear: () => _onSearch('')),
        const SizedBox(height: 12),
        Expanded(
          child: FutureBuilder<List<MemberModel>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return ListView(children: [for (var i = 0; i < 5; i++) RepsiSkeleton.memberListItem()]);
              }
              if (snap.hasError) {
                return RepsiErrorState(
                  message: ownerErrorText(snap.error!, 'Could not load members.'),
                  onRetry: () => setState(() => _future = _load()),
                );
              }
              final members = snap.data ?? const [];
              if (members.isEmpty) {
                return RepsiEmptyState(
                  icon: LucideIcons.users,
                  title: _query.isEmpty ? 'No members yet' : 'No match',
                  message: _query.isEmpty ? 'Add members to your gym first.' : 'Try another name or phone number.',
                );
              }
              return ListView.separated(
                itemCount: members.length,
                separatorBuilder: (context, index) => Divider(height: 1, color: p.borderLight),
                itemBuilder: (context, i) {
                  final m = members[i];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: RepsiAvatar(name: m.fullName, imageUrl: m.avatarUrl, size: 40),
                    title: Text(m.fullName.isEmpty ? 'Member' : m.fullName,
                        style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                    subtitle: (m.phone ?? '').isEmpty
                        ? null
                        : Text(m.phone!, style: AppTypography.caption.copyWith(color: p.textMuted)),
                    trailing: RepsiStatusBadge(status: m.status),
                    onTap: () => Navigator.pop(context, m),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
