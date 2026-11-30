import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/repsi_avatar_picker.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_error_banner.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../post_sign_in.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_layout.dart';

import '../../../l10n/l10n.dart';
class CompleteProfileArgs {
  final String registrationToken;
  final String phone;

  const CompleteProfileArgs({required this.registrationToken, required this.phone});
}

/// Step 3 for a new number: name, email and password create the account (the phone is already
/// verified); an optional photo is uploaded once the account exists. Any gym records that staff
/// created with this phone are linked by the server.
class CompleteProfileView extends ConsumerStatefulWidget {
  final CompleteProfileArgs args;

  const CompleteProfileView({super.key, required this.args});

  @override
  ConsumerState<CompleteProfileView> createState() => _CompleteProfileViewState();
}

class _CompleteProfileViewState extends ConsumerState<CompleteProfileView> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  PickedPhoto? _photo;
  bool _uploadingPhoto = false;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    final notifier = ref.read(authProvider.notifier);
    final created = await notifier.completePhoneSignup(
      registrationToken: widget.args.registrationToken,
      fullName: _name.text,
      email: _email.text,
      password: _password.text,
      accountType: 'independent',
    );
    if (!created || !mounted) return;

    final photo = _photo;
    if (photo != null) {
      setState(() => _uploadingPhoto = true);
      try {
        await notifier.updateAvatar(photo.bytes, photo.filename);
      } catch (_) {
        // The account exists; only the photo is missing. Say so instead of blocking sign-in.
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.profilePhotoUploadFailed)),
          );
        }
      }
      if (!mounted) return;
      setState(() => _uploadingPhoto = false);
    }
    final nextAuth = ref.read(authProvider);
    if (nextAuth.user?.isIndependent == true) {
      context.go(RouteNames.personalOnboarding);
    } else {
      goAfterSignIn(context, nextAuth);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final busy = auth.status == AuthStatus.loading || _uploadingPhoto;
    final error = auth.status == AuthStatus.error ? auth.errorMessage : null;

    return AuthLayout(
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeading(
                title: context.l10n.completeProfileTitle,
                subtitle: Text(context.l10n.completeProfileSubtitle),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Center(
                child: ListenableBuilder(
                  listenable: _name,
                  builder: (context, _) => RepsiAvatarPicker(
                    name: _name.text,
                    previewBytes: _photo?.bytes,
                    busy: _uploadingPhoto,
                    caption: _photo == null ? context.l10n.addProfilePhotoOptional : context.l10n.tapToChange,
                    onPicked: (p) => setState(() => _photo = p),
                    onRemove: () => setState(() => _photo = null),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              if (error != null) ...[
                RepsiErrorBanner(icon: Icons.info_outline_rounded, message: error),
                const SizedBox(height: AppSpacing.lg),
              ],
              RepsiTextField(
                label: context.l10n.fullName,
                hintText: context.l10n.fullNameHint,
                controller: _name,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                validator: (v) => (v ?? '').trim().length < 2 ? context.l10n.enterFullName : null,
              ),
              const SizedBox(height: AppSpacing.lg),
              RepsiTextField(
                label: context.l10n.commonEmail,
                hintText: context.l10n.commonEmailHint,
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                prefixIcon: const Icon(Icons.mail_outline_rounded, size: 20),
                validator: (v) => _emailPattern.hasMatch((v ?? '').trim()) ? null : context.l10n.commonEnterValidEmail,
              ),
              const SizedBox(height: AppSpacing.lg),
              RepsiTextField(
                label: context.l10n.commonPassword,
                hintText: context.l10n.commonAtLeast8Chars,
                controller: _password,
                isPassword: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                onSubmitted: (_) => _submit(),
                validator: (v) => (v ?? '').length < 8 ? context.l10n.commonUseAtLeast8Chars : null,
              ),
              const SizedBox(height: AppSpacing.xxl),
              RepsiButton(
                text: _uploadingPhoto ? context.l10n.uploadingPhoto : context.l10n.commonContinue,
                isFullWidth: true,
                isLoading: busy,
                onPressed: busy ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
