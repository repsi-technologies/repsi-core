import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_avatar_picker.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../gym_admin/views/invite_by_rep_id_view.dart';
import '../providers/member_detail_provider.dart';
import '../providers/member_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/repsi_palette.dart';

/// New member: photo, name, mobile number (what they type at the entrance to check in), and a plan
/// from the gym's own list.
class AddMemberView extends ConsumerStatefulWidget {
  const AddMemberView({super.key});

  @override
  ConsumerState<AddMemberView> createState() => _AddMemberViewState();
}

class _AddMemberViewState extends ConsumerState<AddMemberView> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _emergency = TextEditingController();
  PickedPhoto? _photo;
  String? _gender;
  DateTime? _dob;
  String? _planId;
  bool _busy = false;
  bool _hasId = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _emergency]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 25),
      firstDate: DateTime(now.year - 100),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l = context.l10n;
    final parts = _name.text.trim().split(RegExp(r'\s+'));
    final notifier = ref.read(memberListProvider.notifier);
    final service = ref.read(memberServiceProvider);
    try {
      final member = await notifier.addMember({
        'first_name': parts.first,
        'last_name': parts.skip(1).join(' '),
        'phone': _phone.text.trim(),
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        if (_emergency.text.trim().isNotEmpty) 'emergency_contact': _emergency.text.trim(),
        if (_gender != null) 'gender': _gender,
        if (_dob != null) 'date_of_birth': DateFormat('yyyy-MM-dd').format(_dob!),
        if (_planId != null) 'plan_id': _planId,
      });
      var message = l.memberAdded;
      if (_photo != null) {
        // The member is saved either way; a failed photo can be added again from the profile.
        try {
          notifier.replace(await service.uploadPhoto(member.id, _photo!.bytes, _photo!.filename));
        } catch (_) {
          message = 'Member added, but the photo didn\'t upload. Add it from their profile.';
        }
      }
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } on ApiError catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.memberAddFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    final p = context.palette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.primary,
      backgroundColor: p.surface,
      side: BorderSide(color: selected ? AppColors.primary : p.borderStrong),
      labelStyle: AppTypography.caption.copyWith(color: selected ? AppColors.onPrimary : p.text, fontWeight: FontWeight.w600),
      onSelected: (_) => onTap(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final plans = ref.watch(membershipPlansProvider).valueOrNull ?? const <PlanOption>[];
    final money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    const gap = SizedBox(height: AppSpacing.lg);
    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(text, style: AppTypography.labelMedium.copyWith(color: p.textSecondary)),
        );

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text(l.addNewMember),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RepsiIdQuestion(hasId: _hasId, onChanged: (v) => setState(() => _hasId = v)),
                    gap,
                    if (_hasId)
                      const RepsiIdInviteForm(role: 'member')
                    else ...[
                      Center(
                        child: RepsiAvatarPicker(
                          name: _name.text,
                          previewBytes: _photo?.bytes,
                          size: 120,
                          frontCamera: false,
                          caption: 'Helps staff recognise them at check-in',
                          onPicked: (photo) => setState(() => _photo = photo),
                          onRemove: () => setState(() => _photo = null),
                        ),
                      ),
                      gap,
                      RepsiTextField(
                        label: l.fullNameRequiredLabel,
                        hintText: l.nameHintExample,
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        prefixIcon: const Icon(LucideIcons.user, size: 18),
                        validator: (v) => v == null || v.trim().isEmpty ? l.nameRequired : null,
                      ),
                      gap,
                      RepsiTextField(
                        label: '${l.phoneNumber} *',
                        hintText: '+91 98765 43210',
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        prefixIcon: const Icon(LucideIcons.phone, size: 18),
                        validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 8
                            ? 'Enter their mobile number. They use it to check in.'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(l.signInWithNumberHint, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                      gap,
                      RepsiTextField(
                        label: 'Email (optional)',
                        hintText: l.commonEmailHint,
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        prefixIcon: const Icon(LucideIcons.mail, size: 18),
                        validator: (v) =>
                            (v ?? '').trim().isNotEmpty && !v!.contains('@') ? l.commonEnterValidEmail : null,
                      ),
                      gap,
                      label(l.gender),
                      Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
                        for (final (value, text) in const [('male', 'Male'), ('female', 'Female'), ('other', 'Other')])
                          _chip(
                              text, _gender == value, () => setState(() => _gender = _gender == value ? null : value)),
                      ]),
                      gap,
                      label('Date of birth'),
                      RepsiButton(
                        text: _dob == null ? 'Choose a date' : DateFormat('d MMMM yyyy').format(_dob!),
                        variant: RepsiButtonVariant.outline,
                        isFullWidth: true,
                        leadingIcon: Icon(LucideIcons.cake, size: 18, color: p.text),
                        onPressed: _pickDob,
                      ),
                      gap,
                      RepsiTextField(
                        label: l.emergencyContactPhone,
                        hintText: '+91 98765 00000',
                        controller: _emergency,
                        keyboardType: TextInputType.phone,
                        prefixIcon: const Icon(LucideIcons.phoneCall, size: 18),
                      ),
                      gap,
                      label(l.membershipPlan),
                      if (plans.isEmpty)
                        Text('No plans to choose from. You can give them one later from their profile.',
                            style: AppTypography.bodySmall.copyWith(color: p.textSecondary))
                      else
                        Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
                          _chip(l.noPlan, _planId == null, () => setState(() => _planId = null)),
                          for (final plan in plans)
                            _chip('${plan.name} · ${money.format(plan.price)}', _planId == plan.id,
                                () => setState(() => _planId = plan.id)),
                        ]),
                      const SizedBox(height: AppSpacing.xxl),
                      RepsiButton(
                        text: l.saveMember,
                        isLoading: _busy,
                        onPressed: _submit,
                        isFullWidth: true,
                        size: RepsiButtonSize.large,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
