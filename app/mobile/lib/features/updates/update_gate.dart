import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_version.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../../core/providers/storage_provider.dart';
import '../../core/web/page_reload.dart';
import 'play_update.dart';
import 'update_service.dart';
import '../../app/theme/app_spacing.dart';

const _seenKey = 'repsi_whats_new_seen';

/// Wraps a signed-in shell: once per launch shows "What's new" after an update, or offers a newer
/// release when the server has one. Never blocks: offline or errors simply show nothing.
class UpdateGate extends ConsumerStatefulWidget {
  const UpdateGate({super.key, required this.child});
  final Widget child;

  static bool _checkedThisLaunch = false;

  /// Settings > Check for updates.
  static Future<void> checkNow(BuildContext context, WidgetRef ref) async {
    if (updatesFromPlay) {
      final result = await checkPlayForUpdate();
      if (!context.mounted || result == PlayUpdate.shown) return;
      if (result == PlayUpdate.upToDate) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("You're on the latest version ($appVersion).")));
      } else {
        // Not installed from Google Play, so Play can't answer: show the store page instead.
        await launchUrl(Uri.parse(playStoreUrl), mode: LaunchMode.externalApplication);
      }
      return;
    }
    final latest = await ref.read(updateServiceProvider).latest();
    if (!context.mounted) return;
    if (latest != null && latest.isNewer) {
      await _showUpdate(context, latest);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(latest == null ? "Couldn't check right now. Try again later." : "You're on the latest version ($appVersion).")),
      );
    }
  }

  static Future<void> showWhatsNew(BuildContext context, {String version = appVersion, List<String> notes = whatsNew}) =>
      _sheet(
        context,
        icon: LucideIcons.sparkles,
        title: "What's new in v$version",
        notes: notes,
        primary: 'Got it',
        onPrimary: () {},
      );

  @override
  ConsumerState<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends ConsumerState<UpdateGate> {
  @override
  void initState() {
    super.initState();
    if (UpdateGate._checkedThisLaunch) return;
    UpdateGate._checkedThisLaunch = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    final prefs = ref.read(sharedPreferencesProvider);
    final seen = prefs?.getString(_seenKey);
    // First run on this device (new account or browser): nothing changed for them, so just
    // remember the version. Show what's new only after an actual update.
    if (seen == null) {
      await prefs?.setString(_seenKey, appVersion);
    } else if (compareVersions(appVersion, seen) > 0) {
      await prefs?.setString(_seenKey, appVersion);
      if (!mounted) return;
      await UpdateGate.showWhatsNew(context);
    }
    if (updatesFromPlay) {
      await checkPlayForUpdate();
      return;
    }
    final latest = await ref.read(updateServiceProvider).latest();
    if (!mounted || latest == null || !latest.isNewer) return;
    await _showUpdate(context, latest);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<void> _showUpdate(BuildContext context, AppRelease r) {
  final url = kIsWeb
      ? null
      : switch (defaultTargetPlatform) {
          TargetPlatform.windows => r.downloads['windows'],
          TargetPlatform.linux => r.downloads['linux'],
          _ => r.downloads['web'],
        };
  return _sheet(
    context,
    icon: LucideIcons.download,
    title: 'Update available: v${r.version}',
    subtitle: "You have v$appVersion. Here's what's new:",
    notes: r.notes.take(5).toList(),
    primary: kIsWeb ? 'Update now' : 'Download update',
    onPrimary: () {
      if (kIsWeb) {
        reloadPage();
      } else if (url != null) {
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    },
    secondary: 'Later',
  );
}

Future<void> _sheet(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? subtitle,
  required List<String> notes,
  required String primary,
  required VoidCallback onPrimary,
  String? secondary,
}) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet))),
      builder: (ctx) {
        final p = ctx.palette;
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                  child: Icon(icon, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: AppTypography.headingSmall.copyWith(color: p.text, fontWeight: FontWeight.w700))),
              ]),
              if (subtitle != null) ...[
                const SizedBox(height: 10),
                Text(subtitle, style: AppTypography.body.copyWith(color: p.textSecondary)),
              ],
              const SizedBox(height: 14),
              for (final (i, n) in notes.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      child: Text('${i + 1}', style: AppTypography.caption.copyWith(color: AppColors.onPrimary, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(n, style: AppTypography.body.copyWith(color: p.text))),
                  ]),
                ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  onPrimary();
                },
                child: Text(primary),
              ),
              if (secondary != null) TextButton(onPressed: () => Navigator.pop(ctx), child: Text(secondary)),
            ]),
          ),
        );
      },
    );
