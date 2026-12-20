import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_error_banner.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_layout.dart';

/// When a read-only support token ends, or null for a normal session. The server enforces both;
/// this only decides whether to show [SupportBanner].
DateTime? supportSessionEnds(String? token) {
  try {
    final body = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(token!.split('.')[1])))) as Map;
    if (body['imp'] == null) return null;
    return DateTime.fromMillisecondsSinceEpoch((body['exp'] as num).toInt() * 1000);
  } catch (_) {
    return null;
  }
}

/// Where the control center sends a super admin to look at someone's account. Asks first, so a link
/// can never replace the session on this device by itself.
class SupportEntryView extends ConsumerStatefulWidget {
  const SupportEntryView({super.key, required this.token});
  final String token;

  @override
  ConsumerState<SupportEntryView> createState() => _SupportEntryViewState();
}

class _SupportEntryViewState extends ConsumerState<SupportEntryView> {
  bool _busy = false;
  String? _error;

  Future<void> _open() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).startSupportSession(widget.token);
      if (mounted) context.go(RouteNames.splash);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is ApiError ? e.message : 'Could not open the account. Start support mode again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final valid = supportSessionEnds(widget.token) != null;
    return AuthLayout(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AuthHeading(
          title: 'Support mode',
          subtitle: Text(valid
              ? 'You will see the app as this person. It is read-only and ends by itself after 30 minutes. This device is signed out of its current account.'
              : 'This link does not work. Start support mode again from the control center.'),
        ),
        const SizedBox(height: AppSpacing.xxl),
        if (_error != null) ...[
          RepsiErrorBanner(icon: Icons.info_outline_rounded, message: _error!),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (valid) RepsiButton(text: 'Open read-only view', isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : _open),
      ]),
    );
  }
}

/// Stays above every screen during support mode. Leaving ends the session on the server (audited).
class SupportBanner extends ConsumerStatefulWidget {
  const SupportBanner({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<SupportBanner> createState() => _SupportBannerState();
}

class _SupportBannerState extends ConsumerState<SupportBanner> {
  Timer? _timer;
  DateTime? _ends;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _exit() async {
    _timer?.cancel();
    try {
      await ref.read(apiClientProvider).post<dynamic>('/superadmin/accounts/support-mode/end');
    } catch (_) {} // the token ends by itself
    if (mounted) await ref.read(authProvider.notifier).expireSession();
  }

  @override
  Widget build(BuildContext context) {
    final (token, name) = ref.watch(authProvider.select((s) => (s.token, s.user?.fullName)));
    final ends = supportSessionEnds(token);
    if (ends != _ends) {
      _ends = ends;
      _timer?.cancel();
      final left = ends?.difference(DateTime.now());
      _timer = left == null ? null : Timer(left.isNegative ? Duration.zero : left, _exit);
    }
    if (ends == null) return widget.child;
    return Column(children: [
      Material(
        color: const Color(0xFFFFD54F),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              const Icon(Icons.visibility_outlined, size: 18, color: Colors.black),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Support mode: viewing as ${name ?? 'this person'} (read-only)',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black, fontSize: 13)),
              ),
              TextButton(onPressed: _exit, style: TextButton.styleFrom(foregroundColor: Colors.black), child: const Text('Exit')),
            ]),
          ),
        ),
      ),
      Expanded(child: widget.child),
    ]);
  }
}
