import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/views/sign_out_dialog.dart';
import '../../auth/widgets/auth_layout.dart';
import '../landing/landing_view.dart';

/// "How will you use Repsi?": I run a gym, I am a trainer, I go to a gym, I train on my own.
///
/// Signed out, it chooses the sign-up journey. Signed in with neither a gym nor personal mode (e.g. a
/// fresh Google account), it chooses what to set up; the server decides everything else, so
/// returning users never see this again.
class GetStartedView extends ConsumerWidget {
  const GetStartedView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final user = ref.watch(authProvider.select((s) => s.isAuthenticated ? s.user : null));
    final signedIn = user != null;
    final firstName = (user?.fullName ?? '').trim().split(' ').first;
    final small = AppTypography.bodySmall.copyWith(color: context.palette.textSecondary);

    // Signed in goes straight to that set-up; signed out makes the account first.
    void pick(String journey, String setup) => signedIn
        ? (setup == RouteNames.joinGym ? context.push(setup) : context.go(setup))
        : context.push(RouteNames.signupAs(journey));

    return AuthLayout(
      showBack: !signedIn,
      footer: Center(
        child: signedIn
            ? TextButton(onPressed: () => SignOutDialog.show(context), child: Text(l.startNotYou, style: small))
            : Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(l.startHaveAccount, style: small),
                TextButton(onPressed: () => context.push(RouteNames.login), child: Text(l.startLogIn)),
              ]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeading(
            title: signedIn && firstName.isNotEmpty ? l.startWelcome(firstName) : l.startTitle,
            subtitle: Text(signedIn && firstName.isNotEmpty ? '${l.startTitle} ${l.startHint}' : l.startHint),
          ),
          const SizedBox(height: AppSpacing.xxl),
          for (final (icon, title, body, journey, setup) in [
            (LucideIcons.building2, l.startGym, l.startGymText, 'gym_owner', RouteNames.ownerOnboarding),
            (LucideIcons.clipboardList, l.startTrainer, l.startTrainerText, 'trainer', RouteNames.coachSetup),
            (LucideIcons.dumbbell, l.startMember, l.startMemberText, 'member', RouteNames.joinGym),
            (LucideIcons.footprints, l.startSolo, l.startSoloText, 'independent', RouteNames.personalOnboarding),
          ]) ...[
            RoleChoiceCard(onInk: false, icon: icon, title: title, body: body, onTap: () => pick(journey, setup)),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
