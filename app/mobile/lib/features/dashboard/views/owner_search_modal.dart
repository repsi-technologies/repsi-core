import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../app/theme/app_spacing.dart';

class OwnerSearchModal extends ConsumerStatefulWidget {
  const OwnerSearchModal({super.key});

  @override
  ConsumerState<OwnerSearchModal> createState() => _OwnerSearchModalState();
}

class _OwnerSearchModalState extends ConsumerState<OwnerSearchModal> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _debounceTimer;

  bool _isLoading = false;
  String? _searchError;
  String _query = '';

  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _trainers = [];
  List<Map<String, dynamic>> _features = [];

  late List<String> _recentSearches = [
    context.l10n.commonAttendance,
    context.l10n.memberships,
    context.l10n.reports,
    context.l10n.commonTrainers,
  ];

  List<Map<String, dynamic>> get _staticFeatures => [
    {'id': 'attendance', 'title': context.l10n.commonAttendance, 'description': context.l10n.searchAttendanceDesc, 'category': context.l10n.commonFrontDesk, 'icon': Icons.how_to_reg_rounded, 'route': RouteNames.operations},
    {'id': 'members', 'title': context.l10n.commonMembers, 'description': context.l10n.searchMembersDesc, 'category': context.l10n.commonMembers, 'icon': Icons.groups_rounded, 'route': RouteNames.members},
    {'id': 'leads', 'title': context.l10n.leads, 'description': context.l10n.searchLeadsDesc, 'category': context.l10n.commonFrontDesk, 'icon': Icons.person_search_rounded, 'route': RouteNames.operations},
    {'id': 'finance', 'title': context.l10n.commonFinance, 'description': context.l10n.searchFinanceDesc, 'category': context.l10n.commonFinance, 'icon': Icons.payments_rounded, 'route': RouteNames.finance},
    {'id': 'insights', 'title': context.l10n.businessInsights, 'description': context.l10n.searchInsightsDesc, 'category': context.l10n.insights, 'icon': Icons.insights_rounded, 'route': RouteNames.aiInsights},
    {'id': 'notifications', 'title': context.l10n.commonNotifications, 'description': context.l10n.searchNotificationsDesc, 'category': context.l10n.account, 'icon': Icons.notifications_none_rounded, 'route': RouteNames.notifications},
    {'id': 'settings', 'title': context.l10n.commonSettings, 'description': context.l10n.searchSettingsDesc, 'category': context.l10n.account, 'icon': Icons.settings_outlined, 'route': RouteNames.more},
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounceTimer?.cancel();
    _query = value.trim();

    if (_query.isEmpty) {
      setState(() {
        _isLoading = false;
        _members.clear();
        _trainers.clear();
        _features.clear();
      });
      return;
    }

    setState(() => _isLoading = true);

    _debounceTimer = Timer(const Duration(milliseconds: 250), () {
      _executeSearch(_query);
    });
  }

  Future<void> _executeSearch(String query) async {
    final qLower = query.toLowerCase();

    // 1. Client-side feature match
    final matchedFeatures = _staticFeatures.where((f) {
      final title = (f['title'] as String).toLowerCase();
      final desc = (f['description'] as String).toLowerCase();
      final cat = (f['category'] as String).toLowerCase();
      return title.contains(qLower) || desc.contains(qLower) || cat.contains(qLower);
    }).toList();

    try {
      final apiClient = ref.read(apiClientProvider);
      final res = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.globalSearch,
        queryParameters: {'q': query},
      );

      if (res.data != null && mounted) {
        final data = res.data!;
        final apiMembers = List<Map<String, dynamic>>.from(data['members'] ?? []);
        final apiTrainers = List<Map<String, dynamic>>.from(data['trainers'] ?? []);

        setState(() {
          _members = apiMembers;
          _trainers = apiTrainers;
          _searchError = null;
          _features = matchedFeatures;
          _isLoading = false;
        });
        return;
      }
    } catch (_) {
      // Fall through: only screens and actions can be matched offline.
    }

    if (mounted) {
      setState(() {
        _members = [];
        _trainers = [];
        _searchError = context.l10n.searchFailed;
        _features = matchedFeatures;
        _isLoading = false;
      });
    }
  }

  void _saveRecentSearch(String term) {
    if (term.trim().isEmpty) return;
    setState(() {
      _recentSearches.removeWhere((r) => r.toLowerCase() == term.toLowerCase());
      _recentSearches.insert(0, term.trim());
      if (_recentSearches.length > 6) {
        _recentSearches = _recentSearches.sublist(0, 6);
      }
    });
  }

  void _navigateToRoute(String route, {String? recentTerm}) {
    if (recentTerm != null) {
      _saveRecentSearch(recentTerm);
    }
    Navigator.of(context).pop();
    // Bottom-navigation tabs are switched to, not stacked on top of each other.
    const tabs = {RouteNames.dashboard, RouteNames.members, RouteNames.operations, RouteNames.finance, RouteNames.more};
    tabs.contains(route) ? context.go(route) : context.push(route);
  }

  void _openMemberProfile(String memberId, String memberName) {
    _saveRecentSearch(memberName);
    Navigator.of(context).pop();
    context.push('/members/$memberId');
  }

  void _openMemberAttendance(String memberId, String memberName) {
    _saveRecentSearch(memberName);
    Navigator.of(context).pop();
    context.push('/members/$memberId');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: context.palette.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: context.palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                border: Border.all(color: context.palette.border, width: 1.2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x08000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  Icon(Icons.search_rounded, color: context.palette.textMuted, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _focusNode,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      style: AppTypography.body.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: context.palette.text,
                      ),
                      decoration: InputDecoration(
                        hintText: context.l10n.searchHint,
                        hintStyle: TextStyle(
                          color: context.palette.textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (_isLoading) ...[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                      ),
                    ),
                    const SizedBox(width: 14),
                  ] else if (_searchController.text.isNotEmpty) ...[
                    IconButton(
                      icon: Icon(Icons.close_rounded, size: 18, color: context.palette.textMuted),
                      onPressed: () {
                        _searchController.clear();
                        _onSearchChanged('');
                      },
                    ),
                  ] else ...[
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        context.l10n.commonCancel,
                        style: AppTypography.caption.copyWith(
                          color: context.palette.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          Divider(height: 1, color: context.palette.border),

          // Search Content Body
          Expanded(
            child: _query.isEmpty ? _buildEmptyQueryState() : _buildSearchResultsState(),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyQueryState() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
        // Recent Section
        if (_recentSearches.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.recent,
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: context.palette.textSecondary,
                  letterSpacing: 0.5,
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _recentSearches.clear()),
                child: Text(
                  context.l10n.commonClear,
                  style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: context.palette.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: context.palette.border),
            ),
            child: Column(
              children: _recentSearches.map((item) {
                return ListTile(
                  dense: true,
                  leading: Icon(Icons.history_rounded, size: 18, color: context.palette.textMuted),
                  title: Text(
                    item,
                    style: AppTypography.bodySmall.copyWith(
                      fontWeight: FontWeight.w600,
                      color: context.palette.text,
                    ),
                  ),
                  trailing: Icon(Icons.arrow_outward_rounded, size: 16, color: context.palette.textMuted),
                  onTap: () {
                    _searchController.text = item;
                    _onSearchChanged(item);
                  },
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Quick Access Features Section
        Text(
          context.l10n.quickAccess,
          style: AppTypography.caption.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 12,
            color: context.palette.textSecondary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.2,
          ),
          itemCount: _staticFeatures.length,
          itemBuilder: (context, idx) {
            final f = _staticFeatures[idx];
            return GestureDetector(
              onTap: () => _navigateToRoute(f['route'] as String, recentTerm: f['title'] as String),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(color: context.palette.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: context.palette.primarySoft,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                      ),
                      child: Icon(f['icon'] as IconData, size: 18, color: context.palette.primaryDark),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f['title'] as String,
                            style: AppTypography.bodySmall.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: context.palette.text,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            f['category'] as String,
                            style: AppTypography.caption.copyWith(
                              color: context.palette.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSearchResultsState() {
    final hasResults = _members.isNotEmpty || _trainers.isNotEmpty || _features.isNotEmpty;

    if (!hasResults && !_isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off_rounded, size: 48, color: context.palette.textMuted),
              const SizedBox(height: 12),
              Text(
                _searchError != null ? context.l10n.searchUnavailable : context.l10n.searchNoResults(_query),
                textAlign: TextAlign.center,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: context.palette.text),
              ),
              const SizedBox(height: 6),
              Text(
                _searchError ?? context.l10n.searchEmptyHint,
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(color: context.palette.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
        // 1. MEMBERS GROUP
        if (_members.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  context.l10n.searchMembersHeader(_members.length),
                  style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    color: context.palette.textSecondary,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          ..._members.map((m) => _buildMemberCard(m)),
          const SizedBox(height: 16),
        ],

        // 2. TRAINERS GROUP
        if (_trainers.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              context.l10n.searchTrainersHeader(_trainers.length),
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
                color: context.palette.textSecondary,
                letterSpacing: 0.6,
              ),
            ),
          ),
          ..._trainers.map((t) => _buildTrainerCard(t)),
          const SizedBox(height: 16),
        ],

        // 3. FEATURES GROUP
        if (_features.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              context.l10n.searchFeaturesHeader(_features.length),
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
                color: context.palette.textSecondary,
                letterSpacing: 0.6,
              ),
            ),
          ),
          ..._features.map((f) => _buildFeatureCard(f)),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  Widget _buildMemberCard(Map<String, dynamic> member) {
    final name = (member['name'] as String?) ?? context.l10n.commonMember;
    final code = (member['code'] as String?) ?? '';
    final status = (member['status'] as String?) ?? context.l10n.commonActive;
    final id = (member['id'] as String?) ?? '1';
    final isActive = status.toLowerCase() == 'active';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: context.palette.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x05000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Avatar, Name, Member ID, Status
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: context.palette.primarySoft,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                ),
                alignment: Alignment.center,
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'M',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: context.palette.primaryDark,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: context.palette.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          context.l10n.memberIdLabel,
                          style: AppTypography.caption.copyWith(color: context.palette.textSecondary, fontSize: 12),
                        ),
                        Text(
                          code,
                          style: AppTypography.caption.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            color: context.palette.text,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isActive ? context.palette.successSoft : context.palette.warningSoft,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  border: Border.all(
                    color: isActive ? context.palette.successSoft : context.palette.warningSoft,
                  ),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isActive ? context.palette.success : context.palette.warning,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          Divider(height: 1, color: context.palette.border),
          const SizedBox(height: 10),

          // Detail specs and Actions: Attendance View & Profile View
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Membership Pill
              Row(
                children: [
                  Icon(Icons.card_membership_rounded, size: 14, color: context.palette.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    context.l10n.commonMembership,
                    style: AppTypography.caption.copyWith(color: context.palette.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    status,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isActive ? context.palette.primaryDark : context.palette.warning,
                    ),
                  ),
                ],
              ),

              // Action Buttons: Attendance View & Profile View
              Row(
                children: [
                  OutlinedButton(
                    onPressed: () => _openMemberAttendance(id, name),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide(color: context.palette.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
                    ),
                    child: Text(
                      context.l10n.commonAttendance,
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: context.palette.text,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => _openMemberProfile(id, name),
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
                    ),
                    child: Text(
                      context.l10n.commonProfile,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrainerCard(Map<String, dynamic> trainer) {
    final name = (trainer['name'] as String?) ?? context.l10n.coach;
    final code = (trainer['code'] as String?) ?? '';
    final spec = (trainer['specialization'] as String?) ?? context.l10n.specStrength;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: context.palette.infoSoft,
              borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
              border: Border.all(color: context.palette.infoSoft),
            ),
            child: Icon(Icons.sports_gymnastics_rounded, color: context.palette.info, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: context.palette.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$code • $spec',
                  style: AppTypography.caption.copyWith(color: context.palette.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () {
              _saveRecentSearch(name);
              Navigator.of(context).pop();
              context.push(RouteNames.operations);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.infoSoft,
              foregroundColor: context.palette.info,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
            ),
            child: Text(context.l10n.commonView, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureCard(Map<String, dynamic> feature) {
    final title = feature['title'] as String;
    final desc = feature['description'] as String;
    final cat = feature['category'] as String;
    final route = feature['route'] as String;
    final icon = (feature['icon'] as IconData?) ?? Icons.star_border_rounded;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: context.palette.border),
      ),
      child: ListTile(
        dense: true,
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: context.palette.primarySoft,
            borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
          ),
          child: Icon(icon, color: context.palette.primaryDark, size: 18),
        ),
        title: Text(
          title,
          style: AppTypography.bodySmall.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
            color: context.palette.text,
          ),
        ),
        subtitle: Text(
          desc,
          style: AppTypography.caption.copyWith(color: context.palette.textSecondary, fontSize: 11),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: context.palette.background,
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            border: Border.all(color: context.palette.border),
          ),
          child: Text(
            cat,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: context.palette.textSecondary),
          ),
        ),
        onTap: () => _navigateToRoute(route, recentTerm: title),
      ),
    );
  }
}
