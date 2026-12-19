import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../shared/models/member_model.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_payment_badge.dart';
import '../../../shared/widgets/repsi_search_field.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_status_badge.dart';
import '../providers/member_provider.dart';
import '../../gym_admin/data/member_sections.dart';
import '../../gym_admin/views/member_sections_view.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/repsi_palette.dart';

/// Member directory: search (name, phone, email), membership-state filters, paged rows.
class MembersListView extends ConsumerStatefulWidget {
  const MembersListView({super.key});

  @override
  ConsumerState<MembersListView> createState() => _MembersListViewState();
}

class _MembersListViewState extends ConsumerState<MembersListView> {
  List<(String, String)> get _filters => [('ALL', context.l10n.commonAll), ('ACTIVE', context.l10n.commonActive), ('EXPIRING', context.l10n.endingSoon), ('EXPIRED', context.l10n.commonExpired), ('FROZEN', context.l10n.statusFrozen)];
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) ref.read(memberListProvider.notifier).loadMore();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => ref.read(memberListProvider.notifier).setSearchQuery(value));
  }

  Future<void> _addMember() async {
    await context.push(RouteNames.addMember);
    if (mounted) ref.read(memberListProvider.notifier).fetchMembers();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(memberListProvider);
    final notifier = ref.read(memberListProvider.notifier);
    final text = isDark ? AppColors.darkText : context.palette.text;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : context.palette.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkBackground : context.palette.background,
        title: Text(context.l10n.commonMembers, style: AppTypography.heading.copyWith(color: text, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Member sections',
            icon: Icon(Icons.label_outline_rounded, color: text),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemberSectionsView())),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: FilledButton.icon(
              onPressed: _addMember,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: Text(context.l10n.commonAdd),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 40),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.xs, AppSpacing.xl, AppSpacing.md),
            child: RepsiSearchField(
              hintText: context.l10n.searchMembersHint,
              onChanged: _onSearch,
              onClear: () => notifier.setSearchQuery(''),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              itemCount: _filters.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, i) {
                if (i == _filters.length) return _sectionFilter(state, notifier, isDark, text);
                final (key, label) = _filters[i];
                final selected = state.selectedStatusFilter == key;
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => notifier.setStatusFilter(key),
                  labelStyle: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : text,
                  ),
                  selectedColor: AppColors.primary,
                  backgroundColor: isDark ? AppColors.darkSurface : context.palette.surface,
                  side: BorderSide(color: selected ? AppColors.primary : (isDark ? AppColors.darkBorder : context.palette.border)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(child: _body(state, notifier, isDark)),
        ],
      ),
    );
  }

  /// Section filter: a chip that opens the gym's sections (built-in and its own).
  Widget _sectionFilter(MemberListState state, MemberListNotifier notifier, bool isDark, Color text) {
    final sections = ref.watch(memberSectionsProvider).valueOrNull ?? MemberSection.builtins;
    final selected = state.section != null;
    final label = selected ? MemberSection.labelFor(state.section, sections) : 'Section';
    return PopupMenuButton<String>(
      tooltip: 'Filter by section',
      onSelected: (v) => notifier.setSection(v == '__all' ? null : v),
      itemBuilder: (_) => [
        const PopupMenuItem(value: '__all', child: Text('All sections')),
        for (final s in sections) PopupMenuItem(value: s.key, child: Text(s.label)),
      ],
      child: Chip(
        avatar: Icon(Icons.label_outline_rounded, size: 16, color: selected ? Colors.white : text),
        label: Text(label, overflow: TextOverflow.ellipsis),
        labelStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w600, color: selected ? Colors.white : text),
        backgroundColor: selected ? AppColors.primary : (isDark ? AppColors.darkSurface : context.palette.surface),
        side: BorderSide(color: selected ? AppColors.primary : (isDark ? AppColors.darkBorder : context.palette.border)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
      ),
    );
  }

  Widget _body(MemberListState state, MemberListNotifier notifier, bool isDark) {
    if (state.isLoading && state.members.isEmpty) {
      return ListView(children: [for (var i = 0; i < 8; i++) RepsiSkeleton.memberListItem()]);
    }
    if (state.errorMessage != null && state.members.isEmpty) {
      return RepsiErrorState(title: context.l10n.errorLoadMembers, message: state.errorMessage!, onRetry: notifier.fetchMembers);
    }
    if (state.members.isEmpty) {
      final filtered = state.searchQuery.isNotEmpty || state.selectedStatusFilter != 'ALL' || state.section != null;
      return RepsiEmptyState(
        icon: filtered ? Icons.search_off_rounded : Icons.group_add_outlined,
        title: filtered ? context.l10n.noMembersMatch : context.l10n.noMembersYet,
        message: filtered ? context.l10n.tryAnotherSearch : context.l10n.addFirstMember,
        actionLabel: filtered ? null : context.l10n.addMember,
        onAction: filtered ? null : _addMember,
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: notifier.fetchMembers,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
        itemCount: state.members.length + (state.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, __) => Divider(height: 1, indent: 84, color: isDark ? AppColors.darkBorder : context.palette.border),
        itemBuilder: (context, i) {
          if (i >= state.members.length) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.2))),
            );
          }
          final sections = ref.watch(memberSectionsProvider).valueOrNull ?? MemberSection.builtins;
          final m = state.members[i];
          final section = m.section == null || m.section == 'general' ? null : MemberSection.labelFor(m.section, sections);
          return _MemberRow(member: m, isDark: isDark, section: section);
        },
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final MemberModel member;
  final bool isDark;
  final String? section;

  const _MemberRow({required this.member, required this.isDark, this.section});

  String? _membershipLine(BuildContext context) {
    final end = member.endDate;
    final plan = member.planName;
    if (end == null) return plan;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final when = DateFormat('d MMM').format(end);
    final ending = end.isBefore(today) ? context.l10n.memberEnded(when) : context.l10n.memberEnds(when);
    return plan == null ? ending[0].toUpperCase() + ending.substring(1) : '$plan · $ending';
  }

  @override
  Widget build(BuildContext context) {
    final name = member.fullName.isEmpty ? context.l10n.commonMember : member.fullName;
    final base = _membershipLine(context) ?? member.phone ?? member.email;
    final line = section == null ? base : (base.isEmpty ? section! : '$section · $base');
    return InkWell(
      onTap: () => context.push('/members/${member.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.md),
        child: Row(
          children: [
            RepsiAvatar(name: name, imageUrl: member.avatarUrl, size: 52),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body.copyWith(
                      color: isDark ? AppColors.darkText : context.palette.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (line.isNotEmpty)
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            // Paid, due or expired says more than "Active"; a frozen or suspended account still says so.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                if (member.payment != null) RepsiPaymentBadge(member.payment),
                if (member.payment == null ||
                    !const {MemberStatus.active, MemberStatus.expired}.contains(member.status)) ...[
                  if (member.payment != null) const SizedBox(height: 4),
                  RepsiStatusBadge(status: member.status),
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
