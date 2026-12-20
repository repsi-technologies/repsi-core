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
            color: Colors.white,
            alignment: Alignment.center,
            child: const GoogleLogoIcon(size: 16),
          ),
          onPressed: busy ? null : onGoogle,
        ),
        const SizedBox(height: AppSpacing.md),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _Tile(icon: Icons.phone_iphone_rounded, label: l.continueWithMobile, onPressed: busy ? null : onMobile)),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _Tile(
                  icon: Icons.key_rounded,
                  label: signUp ? l.useEmailPassword : l.mobileAndPassword,
                  onPressed: busy ? null : onEmail,
                ),
              ),
            ],
          ),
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

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  const _Tile({required this.icon, required this.label, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        minimumSize: const Size(0, 104),
        padding: const EdgeInsets.all(14),
        visualDensity: VisualDensity.standard,
        alignment: Alignment.topLeft,
        side: BorderSide(color: p.text),
        shape: const RoundedRectangleBorder(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, size: 22, color: p.text),
          const SizedBox(height: AppSpacing.md),
          Text(label, style: AppTypography.labelLarge.copyWith(color: p.text, height: 1.25)),
        ],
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
