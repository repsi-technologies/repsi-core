import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
import '../post_sign_in.dart';
import '../providers/auth_provider.dart';
import 'verify_otp_view.dart';

class SignupView extends ConsumerStatefulWidget {
  const SignupView({super.key});

  @override
  ConsumerState<SignupView> createState() => _SignupViewState();
}

class _SignupViewState extends ConsumerState<SignupView> {
  int _currentStep = 0; // 0: details, 1: gym code OR email OTP verification
  bool _isIndependent = true;
  final _step1FormKey = GlobalKey<FormState>();
  final _step2FormKey = GlobalKey<FormState>();

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();

  final _gymNameController = TextEditingController();
  final _gymPhoneController = TextEditingController();
  final _gymCityController = TextEditingController();

  String _generatedSlug = '';
  bool _sendingOtp = false;
  bool _otpTestMode = false;
  int _resendIn = 0;
  Timer? _resendTimer;
  String? _localError;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _indianMobile = RegExp(r'^[6-9]\d{9}$');

  @override
  void initState() {
    super.initState();
    _gymNameController.addListener(_updateSlug);
  }

  void _updateSlug() {
    final text = _gymNameController.text.trim().toLowerCase();
    setState(() {
      _generatedSlug = text.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    });
  }

  void _startCountdown(int seconds) {
    _resendTimer?.cancel();
    setState(() => _resendIn = seconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendIn <= 1) {
        t.cancel();
        setState(() => _resendIn = 0);
      } else {
        setState(() => _resendIn--);
      }
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    _gymNameController.dispose();
    _gymPhoneController.dispose();
    _gymCityController.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignup() async {
    setState(() => _localError = null);
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    final ok = await ref.read(authProvider.notifier).loginWithGoogle(
          accountType: _isIndependent ? 'independent' : null,
        );
    if (!mounted || !ok) return;
    final auth = ref.read(authProvider);
    if (_isIndependent) {
      context.go(RouteNames.personalOnboarding);
    } else {
      goAfterSignIn(context, auth);
    }
  }

  Future<void> _requestEmailOtpAndProceed() async {
    if (!_step1FormKey.currentState!.validate()) return;
    if (!_isIndependent) {
      setState(() {
        _localError = null;
        _currentStep = 1;
      });
      return;
    }

    setState(() {
      _sendingOtp = true;
      _localError = null;
    });
    try {
      final res = await ref.read(authServiceProvider).requestEmailOtp(
            email: _emailController.text.trim(),
            purpose: 'auth',
          );
      if (!mounted) return;
      _otpController.clear();
      _otpTestMode = res['test_mode'] == true;
      _startCountdown((res['resend_in'] as num?)?.toInt() ?? 60);
      setState(() => _currentStep = 1);
    } on ApiError catch (e) {
      if (mounted) setState(() => _localError = e.message);
    } catch (_) {
      if (mounted) setState(() => _localError = 'Could not send email verification code. Please try again.');
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  /// WhatsApp sign-up: send a code (purpose 'auth' so new numbers are accepted), verify it, then
  /// finish on the complete-profile screen, which creates an independent account.
  Future<void> _sendWhatsAppCode() async {
    final number = _phoneController.text.trim();
    if (!_indianMobile.hasMatch(number)) {
      setState(() => _localError = context.l10n.enterValid10Digit);
      return;
    }
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    setState(() {
      _sendingOtp = true;
      _localError = null;
    });
    try {
      final challenge = await ref.read(authServiceProvider).requestPhoneOtp(phone: number, country: 'IN', purpose: 'auth');
      if (!mounted) return;
      context.push(
        RouteNames.verifyOtp,
        extra: VerifyOtpArgs(challenge: challenge, nationalNumber: number, purpose: 'auth'),
      );
    } on ApiError catch (e) {
      if (mounted) setState(() => _localError = e.message);
    } catch (_) {
      if (mounted) setState(() => _localError = context.l10n.codeSendFailed);
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  Future<void> _verifyOtpAndCreateIndependent() async {
    final code = _otpController.text.trim();
    if (code.length != 6) {
      setState(() => _localError = 'Enter the 6-digit verification code sent to your email.');
      return;
    }
    setState(() => _localError = null);
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    final ok = await ref.read(authProvider.notifier).signupWithEmailOtp(
          fullName: _fullNameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          emailCode: code,
          accountType: 'independent',
        );
    if (ok && mounted) {
      context.go(RouteNames.personalOnboarding);
    }
  }

  Future<void> _handleGymRegister() async {
    if (!_step2FormKey.currentState!.validate()) return;
    final success = await ref.read(authProvider.notifier).registerMember(
          fullName: _fullNameController.text,
          email: _emailController.text,
          password: _passwordController.text,
          workspaceSlug: _generatedSlug,
          phone: _gymPhoneController.text.isNotEmpty ? _gymPhoneController.text : null,
        );
    if (success && mounted) {
      context.go(RouteNames.userDashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final authState = ref.watch(authProvider);
    final loading = authState.status == AuthStatus.loading;
    final bannerError = _localError ?? (authState.status == AuthStatus.error ? authState.errorMessage : null);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(LucideIcons.arrowLeft, color: p.text),
          onPressed: () {
            if (_currentStep == 1) {
              setState(() {
                _localError = null;
                _currentStep = 0;
              });
            } else {
              context.pop();
            }
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, 0, AppSpacing.xxl, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: _currentStep == 1 ? AppColors.primary : p.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                _currentStep == 0
                    ? (_isIndependent ? 'Start free with REPSI' : context.l10n.createAccountTitle)
                    : (_isIndependent ? 'Verify your email' : context.l10n.joinGymTitle),
                style: AppTypography.headingLarge.copyWith(color: p.text),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _currentStep == 0
                    ? (_isIndependent
                        ? 'Track steps, outdoor runs, gym workouts, and calories — completely free.'
                        : context.l10n.signupStep1)
                    : (_isIndependent
                        ? 'Enter the 6-digit code sent to ${_emailController.text.trim()}'
                        : context.l10n.signupStep2),
                style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xl),
              if (bannerError != null) ...[
                RepsiErrorBanner(icon: Icons.info_outline_rounded, message: bannerError),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (_currentStep == 0)
                _buildStep1(p, loading)
              else if (_isIndependent)
                _buildEmailOtpStep(p, loading)
              else
                _buildGymStep2(p, loading),
              const SizedBox(height: AppSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Already have an account? ', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                  GestureDetector(
                    onTap: () => context.go(RouteNames.login),
                    child: Text(
                      'Sign in',
                      style: AppTypography.bodySmall.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep1(RepsiPalette p, bool loading) {
    return Form(
      key: _step1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Personal (Free)'), icon: Icon(LucideIcons.flame, size: 16)),
              ButtonSegment(value: false, label: Text('Join a Gym'), icon: Icon(LucideIcons.building2, size: 16)),
            ],
            selected: {_isIndependent},
            onSelectionChanged: (sel) => setState(() {
              _isIndependent = sel.first;
              _localError = null;
            }),
          ),
          if (_isIndependent) ...[
            const SizedBox(height: AppSpacing.lg),
            RepsiButton(
              text: 'Continue with Google',
              variant: RepsiButtonVariant.outline,
              isFullWidth: true,
              leadingIcon: const GoogleLogoIcon(size: 18),
              onPressed: loading || _sendingOtp ? null : _handleGoogleSignup,
            ),
            const SizedBox(height: AppSpacing.md),
            RepsiTextField(
              label: context.l10n.commonMobileNumber,
              hintText: '98765 43210',
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              prefixIcon: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                child: Text('+91', style: AppTypography.bodyMedium.copyWith(color: p.textSecondary)),
              ),
              onSubmitted: (_) => _sendWhatsAppCode(),
            ),
            const SizedBox(height: AppSpacing.sm),
            RepsiButton(
              text: context.l10n.sendCodeWhatsApp,
              isFullWidth: true,
              isLoading: _sendingOtp && _currentStep == 0,
              leadingIcon: const WhatsAppMark(size: 20),
              onPressed: loading || _sendingOtp ? null : _sendWhatsAppCode,
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('or sign up with email', style: AppTypography.caption.copyWith(color: p.textMuted)),
                ),
                const Expanded(child: Divider()),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          RepsiTextField(
            label: context.l10n.fullName,
            hintText: context.l10n.nameHintExample,
            controller: _fullNameController,
            textCapitalization: TextCapitalization.words,
            prefixIcon: Icon(LucideIcons.user, size: 18, color: p.textMuted),
            validator: (val) => val == null || val.trim().length < 2 ? context.l10n.fullNameRequired : null,
          ),
          const SizedBox(height: AppSpacing.md),
          RepsiTextField(
            label: context.l10n.commonEmail,
            hintText: 'you@example.com',
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icon(LucideIcons.mail, size: 18, color: p.textMuted),
            validator: (val) {
              final v = val?.trim() ?? '';
              if (v.isEmpty) return context.l10n.emailRequired;
              if (!_emailPattern.hasMatch(v)) return context.l10n.commonEnterValidEmail;
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          RepsiTextField(
            label: context.l10n.commonPassword,
            hintText: context.l10n.commonAtLeast8Chars,
            controller: _passwordController,
            isPassword: true,
            prefixIcon: Icon(LucideIcons.lock, size: 18, color: p.textMuted),
            validator: (val) {
              if (val == null || val.isEmpty) return context.l10n.passwordRequired;
              if (val.length < 8) return context.l10n.commonUseAtLeast8Chars;
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.xxl),
          RepsiButton(
            text: _isIndependent ? 'Verify Email & Create Account' : context.l10n.continueToGym,
            isLoading: loading || _sendingOtp,
            onPressed: loading || _sendingOtp ? null : _requestEmailOtpAndProceed,
            isFullWidth: true,
            size: RepsiButtonSize.large,
            trailingIcon: const Icon(LucideIcons.arrowRight, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailOtpStep(RepsiPalette p, bool loading) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepsiCodeField(
          controller: _otpController,
          autofocus: true,
          onCompleted: (_) => _verifyOtpAndCreateIndependent(),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_otpTestMode)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Test mode active: enter 123456',
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(color: AppColors.primaryDark, fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Tip: Check your Spam or Promotions folder if you don’t see the email within a minute.',
          textAlign: TextAlign.center,
          style: AppTypography.caption.copyWith(color: p.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xl),
        RepsiButton(
          text: 'Verify & Start Training',
          isLoading: loading,
          onPressed: loading ? null : _verifyOtpAndCreateIndependent,
          isFullWidth: true,
          size: RepsiButtonSize.large,
        ),
        const SizedBox(height: AppSpacing.md),
        TextButton(
          onPressed: (_resendIn > 0 || _sendingOtp) ? null : _requestEmailOtpAndProceed,
          child: Text(
            _resendIn > 0 ? 'Resend code in ${_resendIn}s' : 'Resend verification code',
          ),
        ),
      ],
    );
  }

  Widget _buildGymStep2(RepsiPalette p, bool isLoading) {
    return Form(
      key: _step2FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RepsiTextField(
            label: context.l10n.gymCode,
            hintText: 'iron-paradise',
            controller: _gymNameController,
            prefixIcon: Icon(LucideIcons.building, size: 18, color: p.textMuted),
            validator: (val) => val == null || val.trim().isEmpty ? context.l10n.gymCodeRequired : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              color: p.surfaceSubtle,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.globe, size: 14, color: AppColors.primary),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    context.l10n.signupJoining(_generatedSlug.isEmpty ? 'your-gym' : _generatedSlug),
                    style: AppTypography.caption.copyWith(fontWeight: FontWeight.w600, color: p.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          RepsiTextField(
            label: context.l10n.phoneOptional,
            hintText: '+91 98765 43210',
            controller: _gymPhoneController,
            keyboardType: TextInputType.phone,
            prefixIcon: Icon(LucideIcons.phone, size: 18, color: p.textMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          RepsiTextField(
            label: context.l10n.cityOptional,
            hintText: context.l10n.cityHint,
            controller: _gymCityController,
            prefixIcon: Icon(LucideIcons.mapPin, size: 18, color: p.textMuted),
          ),
          const SizedBox(height: AppSpacing.xxl),
          RepsiButton(
            text: context.l10n.createMemberAccount,
            isLoading: isLoading,
            onPressed: _handleGymRegister,
            isFullWidth: true,
            size: RepsiButtonSize.large,
          ),
        ],
      ),
    );
  }
}
