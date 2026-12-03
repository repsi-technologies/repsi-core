import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/google_logo_icon.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_code_field.dart';
import '../../../shared/widgets/repsi_error_banner.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../../shared/widgets/whatsapp_mark.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_layout.dart';
import '../post_sign_in.dart';
import 'verify_otp_view.dart';

enum _Step { choose, emailDetails, emailCode }

/// Account sign-up for one journey ([accountType] `independent` or `gym_owner`), one decision
/// per screen:
/// 1. choose: mobile number → WhatsApp code (default), or Google, or email;
/// 2. emailDetails: name, email, password;
/// 3. emailCode: the 6-digit code sent to that email.
/// The WhatsApp path continues on the shared verify-code and complete-profile screens.
/// Gym members don't sign up here: their gym adds them, and they sign in with that number.
/// Afterwards owners continue to gym setup and individuals to their fitness profile.
class SignupView extends ConsumerStatefulWidget {
  final String accountType;

  const SignupView({super.key, this.accountType = 'independent'});

  @override
  ConsumerState<SignupView> createState() => _SignupViewState();
}

class _SignupViewState extends ConsumerState<SignupView> {
  _Step _step = _Step.choose;

  bool get _owner => widget.accountType == 'gym_owner';

  @override
  void initState() {
    super.initState();
    rememberSignupIntent(widget.accountType);
  }

  final _detailsFormKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();

  bool _sending = false;
  bool _testMode = false;
  int _resendIn = 0;
  Timer? _resendTimer;
  String? _error;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _indianMobile = RegExp(r'^[6-9]\d{9}$');

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _go(_Step step) => setState(() {
        _error = null;
        _step = step;
      });

  void _startCountdown(int seconds) {
    _resendTimer?.cancel();
    setState(() => _resendIn = seconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_resendIn <= 1) {
        t.cancel();
        setState(() => _resendIn = 0);
      } else {
        setState(() => _resendIn--);
      }
    });
  }

  String _messageFor(Object e, String fallback) => e is ApiError && e.message.isNotEmpty ? e.message : fallback;

  // ─── WhatsApp ───────────────────────────────────────────────────────────

  Future<void> _sendWhatsAppCode() async {
    final number = _phoneController.text.trim();
    if (!_indianMobile.hasMatch(number)) {
      setState(() => _error = context.l10n.enterValid10Digit);
      return;
    }
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // 'auth' (not 'login') so a number without an account can sign up.
      final challenge = await ref.read(authServiceProvider).requestPhoneOtp(phone: number, country: 'IN', purpose: 'auth');
      if (!mounted) return;
      context.push(RouteNames.verifyOtp, extra: VerifyOtpArgs(challenge: challenge, nationalNumber: number, purpose: 'auth'));
    } catch (e) {
      if (mounted) setState(() => _error = _messageFor(e, context.l10n.codeSendFailed));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ─── Google ─────────────────────────────────────────────────────────────

  Future<void> _google() async {
    setState(() => _error = null);
    FocusScope.of(context).unfocus();
    final ok = await ref.read(authProvider.notifier).loginWithGoogle(accountType: widget.accountType);
    if (ok && mounted) goAfterSignup(context, ref.read(authProvider), widget.accountType);
  }

  // ─── Email ──────────────────────────────────────────────────────────────

  Future<void> _sendEmailCode() async {
    if (_step == _Step.emailDetails && !_detailsFormKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final res = await ref.read(authServiceProvider).requestEmailOtp(email: _emailController.text.trim(), purpose: 'auth');
      if (!mounted) return;
      _codeController.clear();
      _testMode = res['test_mode'] == true;
      _startCountdown((res['resend_in'] as num?)?.toInt() ?? 60);
      setState(() => _step = _Step.emailCode);
    } catch (e) {
      if (mounted) setState(() => _error = _messageFor(e, 'We couldn\'t send the email code. Check the address and try again.'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _createWithEmailCode() async {
    final code = _codeController.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from your email.');
      return;
    }
    setState(() => _error = null);
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    final ok = await ref.read(authProvider.notifier).signupWithEmailOtp(
          fullName: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          emailCode: code,
          accountType: widget.accountType,
        );
    if (ok && mounted) goAfterSignup(context, ref.read(authProvider), widget.accountType);
  }

  // ─── Layout ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final loading = auth.status == AuthStatus.loading;
    final error = _error ?? (auth.status == AuthStatus.error ? auth.errorMessage : null);
    final p = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary = isDark ? AppColors.darkTextSecondary : p.textSecondary;
    final link = isDark ? AppColors.darkPrimaryLight : p.primaryDark;

    final (title, subtitle) = switch (_step) {
      _Step.choose => _owner
          ? ('Create your gym account', "Start with your account. Next you'll add your gym's details; it takes about 3 minutes.")
          : ('Create your free account', 'Track workouts, runs, steps and meals. No gym needed.'),
      _Step.emailDetails => ('Sign up with email', 'We\'ll email you a 6-digit code to confirm it\'s you.'),
      _Step.emailCode => ('Check your email', 'Enter the code we sent to ${_emailController.text.trim()}.'),
    };

    return PopScope(
      canPop: _step == _Step.choose,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_step == _Step.emailCode ? _Step.emailDetails : _Step.choose);
      },
      child: AuthLayout(
        leading: _step == _Step.choose
            ? null
            : _StepBack(onPressed: () => _go(_step == _Step.emailCode ? _Step.emailDetails : _Step.choose)),
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Already have an account? ', style: AppTypography.bodySmall.copyWith(color: secondary)),
                InkWell(
                  onTap: () => context.go(RouteNames.login),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    child: Text('Sign in', style: AppTypography.bodySmall.copyWith(color: link, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
            if (_step == _Step.choose)
              TextButton(
                onPressed: () => context.pushReplacement(RouteNames.signupAs(_owner ? 'independent' : 'gym_owner')),
                child: Text(
                  _owner ? 'Just tracking your own fitness? Sign up as an individual' : 'Own a gym? Create a gym account instead',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall.copyWith(color: link, fontWeight: FontWeight.w600),
                ),
              ),
            if (_step == _Step.choose && !_owner)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Gym member? Your gym adds you — just sign in with the number they registered.',
                  textAlign: TextAlign.center,
                  style: AppTypography.caption.copyWith(color: secondary),
                ),
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthHeading(title: title, subtitle: Text(subtitle)),
            const SizedBox(height: 32),
            if (error != null) ...[
              RepsiErrorBanner(icon: Icons.info_outline_rounded, message: error),
              const SizedBox(height: AppSpacing.lg),
            ],
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: KeyedSubtree(
                key: ValueKey(_step),
                child: switch (_step) {
                  _Step.choose => _choose(loading),
                  _Step.emailDetails => _emailDetails(loading),
                  _Step.emailCode => _emailCode(loading, p),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choose(bool loading) {
    final busy = loading || _sending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepsiTextField(
          label: context.l10n.commonMobileNumber,
          hintText: '98765 43210',
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.send,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
          prefixIcon: const IndiaDialCode(),
          onSubmitted: (_) => _sendWhatsAppCode(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        RepsiButton(
          text: context.l10n.sendCodeWhatsApp,
          isFullWidth: true,
          size: RepsiButtonSize.large,
          isLoading: _sending,
          leadingIcon: const WhatsAppMark(size: 20),
          onPressed: busy ? null : _sendWhatsAppCode,
        ),
        const SizedBox(height: 32),
        _Divider(),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _QuietButton(
                icon: const GoogleLogoIcon(size: 18),
                label: 'Google',
                onPressed: busy ? null : _google,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _QuietButton(
                icon: Icon(Icons.mail_outline_rounded, size: 18, color: context.palette.text),
                label: 'Email',
                semanticLabel: 'Sign up with email',
                onPressed: busy ? null : () => _go(_Step.emailDetails),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _emailDetails(bool loading) {
    return Form(
      key: _detailsFormKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepsiTextField(
              label: context.l10n.fullName,
              hintText: context.l10n.nameHintExample,
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              validator: (v) => v == null || v.trim().length < 2 ? context.l10n.fullNameRequired : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            RepsiTextField(
              label: context.l10n.commonEmail,
              hintText: 'you@example.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: (v) {
                final s = v?.trim() ?? '';
                if (s.isEmpty) return context.l10n.emailRequired;
                if (!_emailPattern.hasMatch(s)) return context.l10n.commonEnterValidEmail;
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            RepsiTextField(
              label: context.l10n.commonPassword,
              hintText: context.l10n.commonAtLeast8Chars,
              controller: _passwordController,
              isPassword: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onSubmitted: (_) => _sendEmailCode(),
              validator: (v) {
                if (v == null || v.isEmpty) return context.l10n.passwordRequired;
                if (v.length < 8) return context.l10n.commonUseAtLeast8Chars;
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.xxl),
            RepsiButton(
              text: 'Send verification code',
              isFullWidth: true,
              size: RepsiButtonSize.large,
              isLoading: _sending,
              onPressed: loading || _sending ? null : _sendEmailCode,
            ),
          ],
        ),
      ),
    );
  }

  Widget _emailCode(bool loading, RepsiPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepsiCodeField(controller: _codeController, onCompleted: (_) => _createWithEmailCode()),
        if (_testMode) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Test server: use code 123456',
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: AppSpacing.xxl),
        RepsiButton(
          text: 'Create account',
          isFullWidth: true,
          size: RepsiButtonSize.large,
          isLoading: loading,
          onPressed: loading ? null : _createWithEmailCode,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Not in your inbox? Check Spam or Promotions.',
          textAlign: TextAlign.center,
          style: AppTypography.caption.copyWith(color: p.textSecondary),
        ),
        TextButton(
          onPressed: _resendIn > 0 || _sending ? null : _sendEmailCode,
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
          child: Text(_resendIn > 0 ? 'Resend code in ${_resendIn}s' : 'Resend code'),
        ),
      ],
    );
  }
}

class _StepBack extends StatelessWidget {
  final VoidCallback onPressed;
  const _StepBack({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IconButton(
      tooltip: context.l10n.commonBack,
      onPressed: onPressed,
      style: IconButton.styleFrom(fixedSize: const Size.square(44), side: BorderSide(color: p.border)),
      icon: Icon(Icons.arrow_back_rounded, size: 20, color: p.text),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Text('or continue with', style: AppTypography.caption.copyWith(color: p.textSecondary)),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class _QuietButton extends StatelessWidget {
  final Widget icon;
  final String label;
  final String? semanticLabel;
  final VoidCallback? onPressed;

  const _QuietButton({required this.icon, required this.label, this.semanticLabel, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundColor: p.text,
          side: BorderSide(color: p.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 10),
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.button.copyWith(color: p.text)),
            ),
          ],
        ),
      ),
    );
  }
}
