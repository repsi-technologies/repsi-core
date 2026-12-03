import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/views/sign_out_dialog.dart';
import '../../auth/widgets/auth_layout.dart';
import '../landing/landing_view.dart';

/// "How will you use REPSI?"
///
/// Signed out, it chooses the sign-up journey (gym owner or individual) and sends gym members to
/// sign in with the number their gym registered. Signed in with neither a gym nor personal mode
/// (e.g. a fresh Google account), it chooses what to set up; the server decides everything else,
/// so returning users never see this again.
class GetStartedView extends ConsumerWidget {
  const GetStartedView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider.select((s) => s.isAuthenticated ? s.user : null));
    final signedIn = user != null;
    final firstName = (user?.fullName ?? '').trim().split(' ').first;

    void owner() => signedIn ? context.go(RouteNames.ownerOnboarding) : context.push(RouteNames.signupAs('gym_owner'));
    void individual() =>
        signedIn ? context.go(RouteNames.personalOnboarding) : context.push(RouteNames.signupAs('independent'));
    void member() => signedIn ? context.push(RouteNames.joinGym) : context.push(RouteNames.login);

    return AuthLayout(
      showBack: !signedIn,
      footer: signedIn
          ? Center(
              child: TextButton(
                onPressed: () => SignOutDialog.show(context),
                child: Text('Not you? Sign out', style: AppTypography.bodySmall.copyWith(color: context.palette.textSecondary)),
              ),
            )
          : Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Already have an account?', style: AppTypography.bodySmall.copyWith(color: context.palette.textSecondary)),
                  TextButton(onPressed: () => context.push(RouteNames.login), child: const Text('Log in')),
                ],
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeading(
            title: signedIn && firstName.isNotEmpty ? 'Welcome, $firstName' : 'How will you use REPSI?',
            subtitle: Text(signedIn
                ? 'One last thing: how will you use REPSI? You can add the other later.'
                : 'Pick one to start. Each has its own setup, so you only answer what matters to you.'),
          ),
          const SizedBox(height: AppSpacing.xxl),
          RoleChoiceCard(
            onInk: false,
            icon: LucideIcons.building2,
            eyebrow: 'Gym management',
            title: signedIn ? 'Set up my gym' : 'I\'m a Gym Owner',
            body: 'Members, memberships, payments, attendance, trainers and reports.',
            onTap: owner,
          ),
          const SizedBox(height: 12),
          RoleChoiceCard(
            onInk: false,
            icon: LucideIcons.activity,
            eyebrow: 'Personal fitness',
            title: signedIn ? 'Track my own fitness' : 'I\'m an Individual',
            body: 'Workouts, runs, steps, meals and progress. No gym needed.',
            onTap: individual,
          ),
          const SizedBox(height: 12),
          RoleChoiceCard(
            onInk: false,
            icon: LucideIcons.qrCode,
            eyebrow: 'Gym member',
            title: signedIn ? 'Join my gym' : 'My gym uses REPSI',
            body: signedIn
                ? 'Enter your gym\'s code. The gym approves your request.'
                : 'Sign in with the mobile number your gym registered.',
            onTap: member,
          ),
        ],
      ),
    );
  }
}
