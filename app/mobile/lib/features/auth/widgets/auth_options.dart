import 'package:flutter/material.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/google_logo_icon.dart';
import '../../../shared/widgets/repsi_button.dart';

/// The three ways in: Google on its own row (free for us and one tap), then a WhatsApp code and a password side by
/// side. Sign-in takes a mobile number or email with the password; a new account needs an email.
class AuthOptions extends StatelessWidget {
  final bool signUp;
  final bool busy;
  final bool googleLoading;
  final VoidCallback onGoogle;
  final VoidCallback onMobile;
  final VoidCallback onEmail;

  const AuthOptions({
    super.key,
    this.signUp = false,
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
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: const GoogleLogoIcon(size: 16),
          ),
          onPressed: busy ? null : onGoogle,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Row(children: [
            Expanded(child: Divider(height: 1, color: p.border)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text(l.authOr, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
            ),
            Expanded(child: Divider(height: 1, color: p.border)),
          ]),
        ),
        Row(
          children: [
            Expanded(
              child: _SmallOption(
                icon: Icons.phone_iphone_rounded,
                label: l.authMobileShort,
                description: l.continueWithMobile,
                onPressed: busy ? null : onMobile,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _SmallOption(
                icon: Icons.mail_outline_rounded,
                label: l.authEmailShort,
                // Signing in also takes a mobile number with the password.
                description: signUp ? l.useEmailPassword : l.mobileAndPassword,
                onPressed: busy ? null : onEmail,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          l.authGymAddedHint,
          style: AppTypography.bodySmall.copyWith(color: p.textSecondary, height: 1.4),
        ),
      ],
    );
  }
}

class _SmallOption extends StatelessWidget {
  final IconData icon;
  final String label;

  /// The full wording, for screen readers and the tooltip.
  final String description;
  final VoidCallback? onPressed;
  const _SmallOption({required this.icon, required this.label, required this.description, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: description,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          visualDensity: VisualDensity.standard,
          side: BorderSide(color: p.borderStrong),
          shape: AppSpacing.buttonShape,
        ),
        // One line on every phone and in every language: it shrinks a little before it would wrap.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 20, color: p.text),
            const SizedBox(width: 8),
            Text(label, maxLines: 1, style: AppTypography.labelLarge.copyWith(color: p.text)),
          ]),
        ),
      ),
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
