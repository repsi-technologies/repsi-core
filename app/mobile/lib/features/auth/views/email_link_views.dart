import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_error_banner.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_layout.dart';

String _message(Object e, String fallback) => e is ApiError ? e.message : fallback;

String? _passwordProblem(String a, String b) =>
    a.length < 8 ? 'Use at least 8 characters.' : (a != b ? "The passwords don't match." : null);

/// The page behind the link in a password reset email.
class ResetPasswordView extends ConsumerStatefulWidget {
  const ResetPasswordView({super.key, required this.token});
  final String token;

  @override
  ConsumerState<ResetPasswordView> createState() => _ResetPasswordViewState();
}

class _ResetPasswordViewState extends ConsumerState<ResetPasswordView> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  late String? _error = widget.token.isEmpty ? 'This link is incomplete. Ask for a new one.' : null;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final problem = _passwordProblem(_password.text, _again.text);
    if (problem != null) return setState(() => _error = problem);
    setState(() { _busy = true; _error = null; });
    try {
      final session = await ref.read(authServiceProvider).resetPassword(token: widget.token, next: _password.text);
      await ref.read(authProvider.notifier).adoptSession(session);
      if (mounted) context.go(RouteNames.splash);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = _message(e, 'Could not save your password. Try again.'); });
    }
  }

  @override
  Widget build(BuildContext context) => AuthLayout(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const AuthHeading(title: 'Choose a new password'),
          const SizedBox(height: AppSpacing.xxl),
          if (_error != null) ...[
            RepsiErrorBanner(icon: Icons.info_outline_rounded, message: _error!),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (widget.token.isNotEmpty) ...[
            RepsiTextField(label: 'New password', controller: _password, isPassword: true, autofillHints: const [AutofillHints.newPassword]),
            const SizedBox(height: AppSpacing.lg),
            RepsiTextField(label: 'New password again', controller: _again, isPassword: true, onSubmitted: (_) => _save()),
            const SizedBox(height: AppSpacing.xxl),
            RepsiButton(text: 'Save and sign in', isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : _save),
          ],
          const SizedBox(height: AppSpacing.sm),
          TextButton(onPressed: () => context.go(RouteNames.forgotPassword), child: const Text('Ask for a new link')),
        ]),
      );
}

/// The page behind the link in a gym's invitation email. New people choose a password here; people
/// with an account sign in first and come back to accept.
class AcceptInviteView extends ConsumerStatefulWidget {
  const AcceptInviteView({super.key, required this.token});
  final String token;

  @override
  ConsumerState<AcceptInviteView> createState() => _AcceptInviteViewState();
}

class _AcceptInviteViewState extends ConsumerState<AcceptInviteView> {
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();
  Map<String, dynamic>? _invite;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.token.isEmpty) {
      setState(() => _error = 'This invitation link is incomplete.');
      return;
    }
    try {
      final res = await ref.read(apiClientProvider).get<dynamic>('/invitations/verify', queryParameters: {'token': widget.token});
      if (!mounted) return;
      setState(() => _invite = Map<String, dynamic>.from(res.data as Map));
      _name.text = '${_invite!['name'] ?? ''}';
    } catch (e) {
      if (mounted) setState(() => _error = _message(e, 'Could not open this invitation. Check your connection.'));
    }
  }

  Future<void> _accept({required bool signedIn}) async {
    final problem = signedIn ? null : _passwordProblem(_password.text, _again.text);
    if (problem != null) return setState(() => _error = problem);
    setState(() { _busy = true; _error = null; });
    try {
      final res = await ref.read(apiClientProvider).post<dynamic>('/invitations/accept', data: {
        'token': widget.token,
        if (!signedIn) ...{'password': _password.text, 'full_name': _name.text.trim()},
      });
      await ref.read(authProvider.notifier).adoptSession(Map<String, dynamic>.from(res.data as Map));
      if (mounted) context.go(RouteNames.splash);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = _message(e, 'Could not accept the invitation. Try again.'); });
    }
  }

  void _signIn() => context.go(RouteNames.withReturnTo(
      RouteNames.login, Uri(path: RouteNames.acceptInvite, queryParameters: {'token': widget.token})));

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final i = _invite;
    final branches = (i?['branch_names'] as List? ?? const []).join(', ');
    return AuthLayout(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AuthHeading(
          title: i == null ? 'Invitation' : 'Join ${i['gym_name']}',
          subtitle: i == null
              ? null
              : Text([
                  '${i['invited_by_name'] ?? 'A fitness business'} invited you as ${'${i['role']}'.toLowerCase()}.',
                  if (branches.isNotEmpty) 'Branch: $branches.',
                ].join(' ')),
        ),
        const SizedBox(height: AppSpacing.xxl),
        if (_error != null) ...[
          RepsiErrorBanner(icon: Icons.info_outline_rounded, message: _error!),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (i == null && _error == null) const Center(child: CircularProgressIndicator()),
        if (i == null && _error != null)
          RepsiButton(text: 'Go to sign in', isFullWidth: true, onPressed: () => context.go(RouteNames.login)),
        if (i != null && auth.isAuthenticated) ...[
          Text('You are signed in as ${auth.user?.email ?? ''}. This invitation is for ${i['email']}.'),
          const SizedBox(height: AppSpacing.lg),
          RepsiButton(
              text: 'Accept invitation', isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : () => _accept(signedIn: true)),
          TextButton(
            onPressed: _busy
                ? null
                : () async {
                    await ref.read(authProvider.notifier).logout();
                    if (mounted) _signIn();
                  },
            child: const Text('Use a different account'),
          ),
        ] else if (i != null && i['account_exists'] == true) ...[
          Text('${i['email']} already has a Repsi account.'),
          const SizedBox(height: AppSpacing.lg),
          RepsiButton(text: 'Sign in to accept', isFullWidth: true, onPressed: _signIn),
        ] else if (i != null) ...[
          Text('Your sign-in email is ${i['email']}.'),
          const SizedBox(height: AppSpacing.lg),
          RepsiTextField(label: 'Full name', controller: _name, autofillHints: const [AutofillHints.name]),
          const SizedBox(height: AppSpacing.lg),
          RepsiTextField(label: 'Create a password', controller: _password, isPassword: true, autofillHints: const [AutofillHints.newPassword]),
          const SizedBox(height: AppSpacing.lg),
          RepsiTextField(label: 'Password again', controller: _again, isPassword: true, onSubmitted: (_) => _accept(signedIn: false)),
          const SizedBox(height: AppSpacing.xxl),
          RepsiButton(text: 'Create account and join', isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : () => _accept(signedIn: false)),
          TextButton(onPressed: _busy ? null : _signIn, child: const Text('Sign in with Google instead')),
        ],
      ]),
    );
  }
}
