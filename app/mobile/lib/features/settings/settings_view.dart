import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_version.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../../core/localization/app_locale.dart';
import '../../core/localization/locale_provider.dart';
import '../../core/providers/theme_provider.dart';
import '../auth/providers/auth_provider.dart';
import '../auth/views/account_security_dialogs.dart';
import '../auth/views/sign_out_dialog.dart';
import '../../l10n/l10n.dart';
import '../owner_tools/settings/owner_gym_settings_view.dart';
import '../updates/update_gate.dart';
import '../../app/theme/app_spacing.dart';

/// One place for appearance, language, gym settings (owners), updates and sign out.
class SettingsView extends ConsumerWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final theme = ref.watch(themeNotifierProvider);
    final lang = ref.watch(localeNotifierProvider);
    final user = ref.watch(authProvider.select((s) => s.user));
    final owner = user?.isOwner ?? false;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: const Text('Settings'), backgroundColor: p.background, surfaceTintColor: Colors.transparent),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            const _Section('Appearance'),
            _Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SegmentedButton<AppThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: AppThemeMode.light, icon: Icon(LucideIcons.sun, size: 16), label: Text('Light')),
                    ButtonSegment(value: AppThemeMode.dark, icon: Icon(LucideIcons.moon, size: 16), label: Text('Dark')),
                    ButtonSegment(value: AppThemeMode.system, icon: Icon(LucideIcons.smartphone, size: 16), label: Text('System')),
                  ],
                  selected: {theme},
                  onSelectionChanged: (s) => ref.read(themeNotifierProvider.notifier).setTheme(s.first),
                ),
              ),
            ),
            const _Section('Language'),
            _Card(
              child: Column(children: [
                for (final l in AppLanguage.values)
                  ListTile(
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: lang == l ? AppColors.primary : p.surfaceSubtle,
                      child: Text(l.badge, style: TextStyle(fontSize: 12, color: lang == l ? AppColors.onPrimary : p.text, fontWeight: FontWeight.w700)),
                    ),
                    title: Text(l.nativeName, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                    subtitle: Text(l.isBeta ? '${l.englishName} · Beta' : l.englishName, style: TextStyle(color: p.textSecondary)),
                    trailing: lang == l ? const Icon(LucideIcons.check, color: AppColors.primary) : null,
                    onTap: () => ref.read(localeNotifierProvider.notifier).setLanguage(l),
                  ),
              ]),
            ),
            if (owner) ...[
              const _Section('Business'),
              _Card(
                child: _Tile(
                  icon: LucideIcons.building2,
                  title: 'Business profile & billing',
                  subtitle: 'Name, contact, address, plan and invoices',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerGymSettingsView())),
                ),
              ),
            ],
            const _Section('App'),
            _Card(
              child: Column(children: [
                _Tile(
                  icon: LucideIcons.refreshCw,
                  title: 'Check for updates',
                  subtitle: 'You have v$appVersion',
                  onTap: () => UpdateGate.checkNow(context, ref),
                ),
                _Tile(icon: LucideIcons.sparkles, title: "What's new", onTap: () => UpdateGate.showWhatsNew(context)),
                _Tile(
                  icon: LucideIcons.shieldCheck,
                  title: context.l10n.privacyPolicy,
                  onTap: () => launchUrl(Uri.parse('https://repsi.app/privacy'), mode: LaunchMode.externalApplication),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            _Card(
              child: Column(children: [
                _Tile(
                  icon: LucideIcons.link,
                  title: 'Google sign-in',
                  subtitle: 'Connect or disconnect your Google account',
                  onTap: () => showGoogleLinkDialog(context, ref),
                ),
                _Tile(icon: LucideIcons.logOut, title: 'Sign out', onTap: () => SignOutDialog.show(context)),
                _Tile(
                  icon: LucideIcons.trash2,
                  title: context.l10n.deleteAccount,
                  color: p.error,
                  onTap: () => showDeleteAccountDialog(context, ref),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(label.toUpperCase(),
            style: AppTypography.caption.copyWith(color: context.palette.textMuted, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: context.palette.cardBorder,
        ),
        child: Material(type: MaterialType.transparency, child: child),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, this.subtitle, required this.onTap, this.color});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListTile(
      leading: Icon(icon, color: color ?? p.text, size: 20),
      title: Text(title, style: TextStyle(color: color ?? p.text, fontWeight: FontWeight.w600)),
      subtitle: subtitle == null ? null : Text(subtitle!, style: TextStyle(color: p.textSecondary)),
      trailing: color == null ? Icon(LucideIcons.chevronRight, size: 18, color: p.textMuted) : null,
      onTap: onTap,
    );
  }
}
