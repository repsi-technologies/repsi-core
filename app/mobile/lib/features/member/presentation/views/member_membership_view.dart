import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/animations/repsi_stagger.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../../app/theme/repsi_palette.dart';

class MemberMembershipView extends StatelessWidget {
  const MemberMembershipView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: context.palette.text),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          context.l10n.commonMembership,
          style: AppTypography.heading.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontalPadding,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Main Membership Card (Mockup Screen 7)
              RepsiStaggerItem(
                index: 0,
                child: RepsiCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: context.palette.primarySoft,
                            child: Text(
                              'RK',
                              style: TextStyle(
                                color: context.palette.primaryDark,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.l10n.premiumPlan,
                                  style: AppTypography.headingSmall.copyWith(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: context.palette.text,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: context.palette.primarySoft,
                                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                                  ),
                                  child: Text(
                                    context.l10n.commonActive,
                                    style: AppTypography.caption.copyWith(
                                      color: context.palette.primaryDark,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(context.l10n.membershipStartDate, style: AppTypography.caption),
                          Text('26 Aug 2025', style: AppTypography.labelLarge),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(context.l10n.membershipExpires, style: AppTypography.caption),
                          Text('24 Oct 2025', style: AppTypography.labelLarge),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Progress Bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                        child: LinearProgressIndicator(
                          value: 0.65,
                          minHeight: 8,
                          backgroundColor: context.palette.border,
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Actions List
              RepsiStaggerItem(
                index: 1,
                child: Column(
                  children: [
                    _ActionTile(
                      icon: Icons.refresh_rounded,
                      title: context.l10n.renewMembership,
                      onTap: () {},
                    ),
                    const SizedBox(height: 10),
                    _ActionTile(
                      icon: Icons.receipt_long_rounded,
                      title: context.l10n.paymentHistory,
                      onTap: () {},
                    ),
                    const SizedBox(height: 10),
                    _ActionTile(
                      icon: Icons.info_outline_rounded,
                      title: context.l10n.membershipDetails,
                      onTap: () {},
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return RepsiCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          Icon(icon, size: 20, color: context.palette.textSecondary),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: AppTypography.headingSmall.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: context.palette.text,
              ),
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 20, color: context.palette.textMuted),
        ],
      ),
    );
  }
}

