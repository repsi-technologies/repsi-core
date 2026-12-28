import '../../../core/providers/smooth_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../../../app/theme/app_spacing.dart';

/// This gym's channel preferences for the signed-in user (GET/PUT /notifications/preferences).
final notificationPreferencesProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get<Map<String, dynamic>>('/notifications/preferences');
  return res.data ?? const {};
});

/// WhatsApp needs the member's own opt-in (it's recorded with a timestamp), so reminders and
/// receipts only reach WhatsApp once they turn this on.
class WhatsAppOptInTile extends ConsumerStatefulWidget {
  const WhatsAppOptInTile({super.key});

  @override
  ConsumerState<WhatsAppOptInTile> createState() => _WhatsAppOptInTileState();
}

class _WhatsAppOptInTileState extends ConsumerState<WhatsAppOptInTile> {
  bool _saving = false;

  Future<void> _set(bool on) async {
    setState(() => _saving = true);
    try {
      await ref.read(apiClientProvider).put('/notifications/preferences', data: {'whatsapp_enabled': on});
      ref.invalidate(notificationPreferencesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(on ? 'You will get reminders and receipts on WhatsApp.' : 'WhatsApp messages turned off.'),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e is ApiError ? e.message : 'Could not save. Check your connection and try again.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final prefs = ref.watch(notificationPreferencesProvider);
    return prefs.maybeWhen(
      data: (data) {
        final on = data['whatsapp_enabled'] == true;
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: p.cardBorder,
          ),
          child: SwitchListTile(
            value: on,
            onChanged: _saving ? null : _set,
            activeThumbColor: AppColors.primary,
            secondary: const Icon(LucideIcons.messageCircle, color: Color(0xFF25D366)),
            title: Text('WhatsApp reminders',
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
            subtitle: Text(
              on ? 'Payment reminders and receipts also come on WhatsApp.' : 'Get payment reminders and receipts on WhatsApp too.',
              style: AppTypography.caption.copyWith(color: p.textSecondary),
            ),
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}
