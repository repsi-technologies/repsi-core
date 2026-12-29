import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_version.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/auth_layout.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart' show SheetError, errorText;

/// "I am a trainer": one page, then their own space is ready.
class CoachSetupView extends ConsumerStatefulWidget {
  const CoachSetupView({super.key});

  @override
  ConsumerState<CoachSetupView> createState() => _CoachSetupViewState();
}

class _CoachSetupViewState extends ConsumerState<CoachSetupView> {
  late final _name = TextEditingController(text: _suggested());
  late final _phone = TextEditingController(text: ref.read(authProvider).user?.phone ?? '');
  final _city = TextEditingController();
  final _teach = TextEditingController();
  final _link = TextEditingController();
  String? _error;
  bool _busy = false;

  String _suggested() {
    final n = (ref.read(authProvider).user?.fullName ?? '').trim();
    return n.isEmpty ? '' : '$n Coaching';
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _city, _teach, _link]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l = context.l10n;
    if (_phone.text.replaceAll(RegExp(r'\D'), '').length < 10) return setState(() => _error = l.enterValid10Digit);
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    try {
      final res = await ref.read(apiClientProvider).post<dynamic>('/onboarding/coaching', data: {
        if (_name.text.trim().isNotEmpty) 'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        if (_city.text.trim().isNotEmpty) 'city': _city.text.trim(),
        if (_teach.text.trim().isNotEmpty) 'specialization': _teach.text.trim(),
        if (_link.text.trim().isNotEmpty) 'default_meeting_link': _link.text.trim(),
      });
      await ref.read(authProvider.notifier).adoptSession(Map<String, dynamic>.from((res.data as Map)['session'] as Map));
      HapticFeedback.mediumImpact();
      if (mounted) context.go(RouteNames.coachDashboard);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = errorText(e, l.errorGeneric); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, p = context.palette;
    const gap = SizedBox(height: 16);
    return AuthLayout(
      audience: AuthAudience.trainer,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AuthHeading(title: l.coachSetupTitle, subtitle: Text(l.coachSetupText)),
        const SizedBox(height: 28),
        RepsiTextField(label: l.coachName, controller: _name, textCapitalization: TextCapitalization.words, textInputAction: TextInputAction.next),
        gap,
        RepsiTextField(
            label: l.commonMobileNumber, hintText: '98765 43210', controller: _phone,
            keyboardType: TextInputType.phone, textInputAction: TextInputAction.next),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(l.coachPhoneHint, style: AppTypography.caption.copyWith(color: p.textSecondary)),
        ),
        gap,
        RepsiTextField(label: l.coachSpecialization, hintText: l.coachSpecializationHint, controller: _teach, textInputAction: TextInputAction.next),
        gap,
        RepsiTextField(label: l.coachCity, controller: _city, textCapitalization: TextCapitalization.words, textInputAction: TextInputAction.next),
        gap,
        RepsiTextField(
            label: l.coachMeetingOptional, hintText: 'https://meet.google.com/…', controller: _link,
            keyboardType: TextInputType.url, textInputAction: TextInputAction.done, onSubmitted: (_) => _save()),
        const SizedBox(height: 20),
        if (_error != null) SheetError(_error!),
        RepsiButton(text: l.coachFinish, isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : _save),
        const SizedBox(height: 12),
        // Google Play: prices for plans bought elsewhere stay out of the app.
        if (!isPlayStoreBuild) Text(l.coachPriceNote, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.textSecondary)),
      ]),
    );
  }
}
