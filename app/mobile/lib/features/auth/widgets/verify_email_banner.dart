import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../providers/auth_provider.dart';

/// Wraps a dashboard: until the account email is verified, shows a slim prompt on top that
/// sends a 6-digit code and confirms it. Dismissable for this app session.
class VerifyEmailGate extends ConsumerStatefulWidget {
  const VerifyEmailGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<VerifyEmailGate> createState() => _VerifyEmailGateState();
}

class _VerifyEmailGateState extends ConsumerState<VerifyEmailGate> {
  static bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.user));
    final show = !_dismissed && user != null && !user.emailVerified && user.email.contains('@');
    if (!show) return widget.child;
    final p = context.palette;
    return Column(children: [
      Material(
        color: p.primarySoft,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
            child: Row(children: [
              const Icon(LucideIcons.mailCheck, size: 18, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Verify your email ${user.email} to secure your account.',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.text)),
              ),
              TextButton(onPressed: () => showVerifyEmailDialog(context, ref), child: const Text('Verify')),
              IconButton(
                tooltip: 'Later',
                icon: Icon(LucideIcons.x, size: 16, color: p.textMuted),
                onPressed: () => setState(() => _dismissed = true),
              ),
            ]),
          ),
        ),
      ),
      Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: widget.child)),
    ]);
  }
}

Future<void> showVerifyEmailDialog(BuildContext context, WidgetRef ref) async {
  final api = ref.read(apiClientProvider);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await api.post(ApiEndpoints.myEmailOtpRequest);
  } on ApiError catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return;
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Could not send the code. Try again.')));
    return;
  }
  if (!context.mounted) return;
  final code = TextEditingController();
  String? error;
  var busy = false;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: const Text('Enter the code we emailed you'),
        content: TextField(
          controller: code,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: InputDecoration(hintText: '6-digit code', errorText: error),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    setLocal(() => busy = true);
                    try {
                      await api.post(ApiEndpoints.myEmailVerify, data: {'code': code.text.trim()});
                      await ref.read(authProvider.notifier).markEmailVerified();
                      if (ctx.mounted) Navigator.pop(ctx);
                      messenger.showSnackBar(const SnackBar(content: Text('Email verified. Thank you!')));
                    } on ApiError catch (e) {
                      setLocal(() {
                        error = e.message;
                        busy = false;
                      });
                    } catch (_) {
                      setLocal(() {
                        error = 'Could not verify. Try again.';
                        busy = false;
                      });
                    }
                  },
            child: const Text('Verify'),
          ),
        ],
      ),
    ),
  );
  code.dispose();
}
