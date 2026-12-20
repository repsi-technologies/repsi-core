import 'package:flutter/material.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/google_logo_icon.dart';
import '../../../shared/widgets/repsi_button.dart';

/// The three ways in, in the order REPSI wants them used: Google (free for us and one tap), then a mobile
/// number (each WhatsApp code costs money), then email and password. Shared by sign-in and sign-up.
class AuthOptions extends StatelessWidget {
  final bool busy;
  final bool googleLoading;
  final VoidCallback onGoogle;
  final VoidCallback onMobile;
  final VoidCallback onEmail;

  const AuthOptions({
    super.key,
    required this.busy,
    required this.googleLoading,
    required this.onGoogle,
    required this.onMobile,
    required this.onEmail,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepsiButton(
          text: l.continueWithGoogle,
          isFullWidth: true,
          size: RepsiButtonSize.large,
          isLoading: googleLoading,
          // Google's logo keeps its own colours on a white tile.
          leadingIcon: Container(
            width: 26,
            height: 26,
            color: Colors.white,
            alignment: Alignment.center,
            child: const GoogleLogoIcon(size: 16),
          ),
          onPressed: busy ? null : onGoogle,
        ),
        const SizedBox(height: AppSpacing.md),
        RepsiButton(
          text: l.continueWithMobile,
          isFullWidth: true,
          size: RepsiButtonSize.large,
          variant: RepsiButtonVariant.outline,
          leadingIcon: Icon(Icons.phone_iphone_rounded, size: 20, color: p.text),
          onPressed: busy ? null : onMobile,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          l.authGymAddedHint,
          textAlign: TextAlign.center,
          style: AppTypography.caption.copyWith(color: p.textSecondary, height: 1.4),
        ),
        const SizedBox(height: AppSpacing.md),
        TextButton(
          onPressed: busy ? null : onEmail,
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: p.text),
          child: Text(l.useEmailPassword, style: AppTypography.labelLarge.copyWith(color: p.text)),
        ),
      ],
    );
  }
}

/// Back to the three options, from the mobile or email form.
class AuthBackToOptions extends StatelessWidget {
  final VoidCallback? onPressed;
  const AuthBackToOptions({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: p.textSecondary),
        child: Text(context.l10n.otherWaysToSignIn, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
      ),
    );
  }
}
