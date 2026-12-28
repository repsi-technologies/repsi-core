import '../../auth/post_sign_in.dart' show homeFor;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../shared/animations/repsi_press.dart';
import '../../../shared/animations/repsi_stagger.dart';
import '../../../shared/models/workspace_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/workspace_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/repsi_palette.dart';

class WorkspaceSelectionView extends ConsumerStatefulWidget {
  const WorkspaceSelectionView({super.key});

  @override
  ConsumerState<WorkspaceSelectionView> createState() => _WorkspaceSelectionViewState();
}

class _WorkspaceSelectionViewState extends ConsumerState<WorkspaceSelectionView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(workspaceProvider.notifier).fetchWorkspaces().then((_) {
        final currentWorkspaces = ref.read(workspaceProvider).workspaces;
        if (mounted && currentWorkspaces.length == 1) {
          _onSelectWorkspaceModel(currentWorkspaces.first);
        }
      });
    });
  }

  Future<void> _onSelectWorkspaceModel(WorkspaceModel workspace) async {
    ref.read(workspaceProvider.notifier).selectWorkspace(workspace);
    final auth = ref.read(authProvider.notifier);
    // The sign-in itself names the gym, so another gym needs a new one from the server.
    if (ref.read(authProvider).user?.workspaceId != workspace.id) {
      if (!await auth.switchWorkspace(workspace.id)) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.spaceSwitchFailed)));
        return;
      }
    } else {
      await auth.updateActiveWorkspace(workspace.id, workspace.slug);
    }
    if (mounted) context.go(homeFor(ref.read(authProvider)));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final ownerName = (user?.fullName.isNotEmpty == true)
        ? user!.fullName
        : (user?.email.split('@').first ?? context.l10n.commonOwner);
    final workspaceState = ref.watch(workspaceProvider);
    final workspaces = workspaceState.workspaces;

    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontalPadding,
            vertical: 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top logo header
              RepsiStaggerItem(
                index: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Image.asset(
                      'assets/logos/primary_logo.png',
                      height: 32,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Text(
                        'Repsi',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: context.palette.primaryDark,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.logout_rounded, color: context.palette.textSecondary),
                      tooltip: context.l10n.commonSignOut,
                      onPressed: () {
                        ref.read(authProvider.notifier).logout();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Greeting & Title
              RepsiStaggerItem(
                index: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.workspaceGreeting(ownerName),
                      style: AppTypography.caption.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.palette.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.l10n.chooseGym,
                      style: AppTypography.heading.copyWith(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: context.palette.text,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.l10n.chooseGymSubtitle,
                      style: AppTypography.bodySmall.copyWith(
                        color: context.palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Workspace cards list
              if (workspaceState.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else if (workspaces.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.onPrimary,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                    border: Border.all(color: context.palette.border),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.fitness_center_outlined, size: 40, color: context.palette.textMuted),
                      const SizedBox(height: 12),
                      Text(
                        context.l10n.noGymsFound,
                        style: AppTypography.headingSmall.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.l10n.registerGymOnWeb,
                        textAlign: TextAlign.center,
                        style: AppTypography.caption.copyWith(color: context.palette.textSecondary),
                      ),
                    ],
                  ),
                )
              else
                ...workspaces.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final gym = entry.value;

                  return RepsiStaggerItem(
                    index: 2 + idx,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                          border: Border.all(color: context.palette.border, width: 1),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: context.palette.primarySoft,
                                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: gym.isActive ? AppColors.primary : context.palette.error,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        gym.isActive ? context.l10n.commonActive : context.l10n.commonSuspended,
                                        style: AppTypography.caption.copyWith(
                                          color: context.palette.primaryDark,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  gym.city ?? context.l10n.gymWorkspace,
                                  style: AppTypography.caption.copyWith(
                                    color: context.palette.textMuted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              gym.name,
                              style: AppTypography.headingSmall.copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: context.palette.text,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              context.l10n.workspaceSlug(gym.slug),
                              style: AppTypography.caption.copyWith(
                                color: context.palette.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerRight,
                              child: RepsiPress(
                                onTap: () => _onSelectWorkspaceModel(gym),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        context.l10n.openWorkspace,
                                        style: AppTypography.bodySmall.copyWith(
                                          color: AppColors.onPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(Icons.arrow_forward_rounded, color: AppColors.onPrimary, size: 16),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),

              const SizedBox(height: 20),
              RepsiPress(
                onTap: () async {
                  final ok = await ref.read(authProvider.notifier).activateIndependentMode();
                  if (ok && context.mounted) {
                    context.go(RouteNames.personalOnboarding);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.palette.primarySoft,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.fitness_center_rounded, color: AppColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Use REPSI Personal Fitness',
                              style: AppTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                color: context.palette.text,
                              ),
                            ),
                            Text(
                              'Track workouts, activities, PRs & AI Coach without a gym',
                              style: AppTypography.caption.copyWith(color: context.palette.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_rounded, color: AppColors.primary, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Footnote about website workspace creation
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.palette.surface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    border: context.palette.cardBorder,
                  ),
                  child: Column(
                    children: [
                      Text(
                        context.l10n.registerAnotherGym,
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                          color: context.palette.text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.createGymOnDesktop,
                        textAlign: TextAlign.center,
                        style: AppTypography.caption.copyWith(
                          color: context.palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
