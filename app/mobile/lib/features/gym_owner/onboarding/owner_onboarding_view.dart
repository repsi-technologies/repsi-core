import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/config/app_config.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../core/responsive/responsive.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_error_banner.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../../shared/widgets/repsi_white_logo.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/views/sign_out_dialog.dart';
import 'owner_onboarding_api.dart';

enum _Step { welcome, gym, hours, brand, launch }

/// Gym owner setup, separate from personal onboarding: never asks fitness questions.
///
/// 1. welcome, 2. gym details (creates the gym), 3. hours & region, 4. logo (optional),
/// 5. launch. Every step saves to the server, so a refresh, another device or a later sign-in
/// resumes at the first unfinished step. Only what the server needs to open the gym is required.
class OwnerOnboardingView extends ConsumerStatefulWidget {
  const OwnerOnboardingView({super.key});

  @override
  ConsumerState<OwnerOnboardingView> createState() => _OwnerOnboardingViewState();
}

class _OwnerOnboardingViewState extends ConsumerState<OwnerOnboardingView> {
  _Step _step = _Step.welcome;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  OwnerOnboardingState? _state;

  final _gymForm = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _region = TextEditingController();
  final _postal = TextEditingController();
  String? _gymType;

  String _timezone = 'Asia/Kolkata';
  String _currency = 'INR';
  TimeOfDay _weekOpen = const TimeOfDay(hour: 6, minute: 0);
  TimeOfDay _weekClose = const TimeOfDay(hour: 22, minute: 0);
  bool _sundayOpen = false;
  TimeOfDay _sunOpen = const TimeOfDay(hour: 7, minute: 0);
  TimeOfDay _sunClose = const TimeOfDay(hour: 12, minute: 0);

  String? _logoUrl;

  static const _gymTypes = ['Gym', 'Fitness studio', 'CrossFit box', 'Yoga studio', 'Martial arts', 'Sports club'];
  static const _timezones = [
    ('Asia/Kolkata', 'India (IST)'),
    ('Asia/Dubai', 'UAE (GST)'),
    ('Asia/Singapore', 'Singapore'),
    ('Europe/London', 'United Kingdom'),
    ('America/New_York', 'US Eastern'),
    ('America/Los_Angeles', 'US Pacific'),
    ('Australia/Sydney', 'Australia (Sydney)'),
  ];
  static const _currencies = ['INR', 'AED', 'SGD', 'GBP', 'USD', 'EUR', 'AUD'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _address, _city, _region, _postal]) {
      c.dispose();
    }
    super.dispose();
  }

  String _message(Object e) =>
      e is ApiError && e.message.isNotEmpty ? e.message : 'Something went wrong. Check your connection and try again.';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await ref.read(ownerOnboardingApiProvider).state();
      if (!mounted) return;
      _apply(s, resume: true);
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Prefills from the server and, on first load, resumes at the first unfinished step.
  void _apply(OwnerOnboardingState s, {bool resume = false}) {
    final p = s.profile;
    final user = ref.read(authProvider).user;
    String pick(String key, String? fallback) => (p[key]?.toString().isNotEmpty == true) ? p[key].toString() : (fallback ?? '');
    if (_name.text.isEmpty) _name.text = pick('name', '');
    if (_phone.text.isEmpty) _phone.text = _national(pick('phone', s.user['phone']?.toString() ?? user?.phone));
    if (_email.text.isEmpty) _email.text = pick('business_email', s.user['email']?.toString() ?? user?.email);
    if (_address.text.isEmpty) _address.text = pick('address_line1', '');
    if (_city.text.isEmpty) _city.text = pick('city', '');
    if (_region.text.isEmpty) _region.text = pick('state', '');
    if (_postal.text.isEmpty) _postal.text = pick('postal_code', '');
    _gymType ??= p['gym_type']?.toString();
    if (p['timezone'] != null && _timezones.any((t) => t.$1 == p['timezone'])) _timezone = p['timezone'].toString();
    if (p['currency'] != null && _currencies.contains(p['currency'])) _currency = p['currency'].toString();
    _logoUrl = AppConfig.resolveMediaUrl(p['logo_url']?.toString());
    final hours = p['opening_hours'];
    if (hours is Map) {
      final mon = hours['mon'];
      if (mon is Map && mon['closed'] != true) {
        _weekOpen = _parse(mon['open']) ?? _weekOpen;
        _weekClose = _parse(mon['close']) ?? _weekClose;
      }
      final sun = hours['sun'];
      if (sun is Map) {
        _sundayOpen = sun['closed'] != true;
        if (_sundayOpen) {
          _sunOpen = _parse(sun['open']) ?? _sunOpen;
          _sunClose = _parse(sun['close']) ?? _sunClose;
        }
      }
    }
    setState(() {
      _state = s;
      if (resume) {
        _step = !s.hasWorkspace
            ? _Step.welcome
            : !s.businessDone
                ? _Step.gym
                : !s.preferencesDone
                    ? _Step.hours
                    : _Step.launch;
      }
    });
  }

  static String _national(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 && digits.startsWith('91') ? digits.substring(digits.length - 10) : digits;
  }

  static TimeOfDay? _parse(Object? hhmm) {
    final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(hhmm?.toString() ?? '');
    return m == null ? null : TimeOfDay(hour: int.parse(m[1]!), minute: int.parse(m[2]!));
  }

  static String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  void _go(_Step step) {
    HapticFeedback.selectionClick();
    setState(() {
      _error = null;
      _step = step;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ─── Step actions ───────────────────────────────────────────────────────

  Future<void> _saveGym() async {
    if (!_gymForm.currentState!.validate()) return;
    await _run(() async {
      final result = await ref.read(ownerOnboardingApiProvider).saveBusiness({
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'phone_country': 'IN',
        if (_email.text.trim().isNotEmpty) 'business_email': _email.text.trim(),
        if (_gymType != null) 'gym_type': _gymType,
        'address_line1': _address.text.trim(),
        'city': _city.text.trim(),
        if (_region.text.trim().isNotEmpty) 'state': _region.text.trim(),
        if (_postal.text.trim().isNotEmpty) 'postal_code': _postal.text.trim(),
        'country_code': 'IN',
        'country': 'India',
      });
      // The token is now scoped to the new gym (role OWNER, setup unfinished).
      await ref.read(authProvider.notifier).adoptSession(result.session);
      if (!mounted) return;
      _apply(result.state);
      _go(_Step.hours);
    });
  }

  Future<void> _saveHours() async {
    if (_hhmm(_weekOpen).compareTo(_hhmm(_weekClose)) >= 0 ||
        (_sundayOpen && _hhmm(_sunOpen).compareTo(_hhmm(_sunClose)) >= 0)) {
      setState(() => _error = 'Closing time must be after opening time.');
      return;
    }
    Map<String, dynamic> open(TimeOfDay a, TimeOfDay b) => {'closed': false, 'open': _hhmm(a), 'close': _hhmm(b)};
    await _run(() async {
      final s = await ref.read(ownerOnboardingApiProvider).savePreferences({
        'timezone': _timezone,
        'currency': _currency,
        'locale': 'en-IN',
        'opening_hours': {
          for (final d in const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat']) d: open(_weekOpen, _weekClose),
          'sun': _sundayOpen ? open(_sunOpen, _sunClose) : {'closed': true},
        },
        'closed_dates': const [],
      });
      if (!mounted) return;
      _apply(s);
      _go(_Step.brand);
    });
  }

  Future<void> _pickLogo() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512, imageQuality: 88);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    await _run(() async {
      final url = await ref.read(ownerOnboardingApiProvider).uploadLogo(bytes, file.name);
      if (mounted) setState(() => _logoUrl = AppConfig.resolveMediaUrl(url));
    });
  }

  Future<void> _launch() async {
    await _run(() async {
      final api = ref.read(ownerOnboardingApiProvider);
      // Branch (created with the gym) and team (invite later from the dashboard) are confirmed here.
      await api.advance('branches');
      await api.advance('team');
      final session = await api.complete();
      await ref.read(authProvider.notifier).adoptSession(session);
      if (mounted) context.go(RouteNames.dashboard);
    });
  }

  // ─── Layout ─────────────────────────────────────────────────────────────

  static const _titles = {
    _Step.welcome: 'Welcome',
    _Step.gym: 'Gym details',
    _Step.hours: 'Hours & region',
    _Step.brand: 'Branding',
    _Step.launch: 'Launch',
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final desktop = context.isDesktopUp;
    final content = _loading
        ? const Center(child: CircularProgressIndicator())
        : _StepBody(
            key: ValueKey(_step),
            child: switch (_step) {
              _Step.welcome => _welcome(),
              _Step.gym => _gym(),
              _Step.hours => _hours(),
              _Step.brand => _brand(),
              _Step.launch => _launchStep(),
            },
          );

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: p.background,
        body: SafeArea(
          child: desktop
              ? Row(
                  children: [
                    _StepRail(
                      steps: _Step.values.map((s) => _titles[s]!).toList(),
                      current: _step.index,
                      gymName: _state?.profile['name']?.toString(),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 56),
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: content),
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    _MobileProgress(current: _step.index, count: _Step.values.length, title: _titles[_step]!),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        child: Center(
                          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: content),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _heading(String title, String subtitle) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppTypography.display.copyWith(fontSize: 30, height: 1.15, letterSpacing: -0.8, color: p.text),
          ),
        ),
        const SizedBox(height: 8),
        Text(subtitle, style: AppTypography.body.copyWith(color: p.textSecondary, height: 1.5)),
        const SizedBox(height: 28),
        if (_error != null) ...[
          RepsiErrorBanner(icon: Icons.info_outline_rounded, message: _error!, onRetry: _state == null ? _load : null),
          const SizedBox(height: 20),
        ],
      ],
    );
  }

  Widget _actions({required String primary, required VoidCallback? onPrimary, VoidCallback? onBack, String? secondary, VoidCallback? onSecondary}) {
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Row(
        children: [
          if (onBack != null) ...[
            RepsiButton(text: 'Back', variant: RepsiButtonVariant.outline, onPressed: _busy ? null : onBack),
            const SizedBox(width: 12),
          ],
          if (secondary != null) ...[
            RepsiButton(text: secondary, variant: RepsiButtonVariant.ghost, onPressed: _busy ? null : onSecondary),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: RepsiButton(
              text: primary,
              isFullWidth: true,
              isLoading: _busy,
              onPressed: _busy ? null : onPrimary,
              trailingIcon: const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _welcome() {
    final p = context.palette;
    final first = (ref.read(authProvider).user?.fullName ?? '').trim().split(' ').first;
    const points = [
      (LucideIcons.users, 'Members & memberships', 'Plans, renewals and expiry reminders in one place.'),
      (LucideIcons.wallet, 'Payments', 'Record payments, approve proofs and see what\'s due.'),
      (LucideIcons.qrCode, 'Check-ins', 'QR attendance and your gym code for join requests.'),
      (LucideIcons.dumbbell, 'Trainers & workouts', 'Assign trainers, plans and track progress.'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(first.isEmpty ? 'Let\'s set up your gym' : 'Let\'s set up your gym, $first',
            'Three short steps: your gym\'s details, opening hours, and a logo if you have one. You can change everything later in Settings.'),
        for (final (icon, title, body) in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 20, color: context.isDarkMode ? AppColors.primaryBright : AppColors.primaryDark),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                      const SizedBox(height: 2),
                      Text(body, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        _actions(primary: 'Start setup', onPrimary: () => _go(_Step.gym)),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: () => SignOutDialog.show(context),
            child: Text('Not setting up a gym? Sign out', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
          ),
        ),
      ],
    );
  }

  Widget _gym() {
    final p = context.palette;
    String? required(String? v, String label) => (v == null || v.trim().length < 2) ? 'Enter your $label.' : null;
    final twoCol = context.isTabletUp;
    Widget pair(Widget a, Widget b) => twoCol
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 14), Expanded(child: b)])
        : Column(children: [a, const SizedBox(height: 16), b]);

    return Form(
      key: _gymForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Tell us about your gym', 'Shown on invoices, receipts and your members\' app.'),
          RepsiTextField(
            label: 'Gym name',
            hintText: 'e.g. Apex Fitness',
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (v) => required(v, 'gym\'s name'),
          ),
          const SizedBox(height: 16),
          Text('Type', style: AppTypography.labelMedium.copyWith(color: p.textSecondary)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in _gymTypes)
                ChoiceChip(
                  label: Text(t),
                  selected: _gymType == t,
                  onSelected: (on) => setState(() => _gymType = on ? t : null),
                ),
            ],
          ),
          const SizedBox(height: 20),
          pair(
            RepsiTextField(
              label: 'Business phone',
              hintText: '98765 43210',
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch(v?.trim() ?? '') ? null : 'Enter a valid 10-digit mobile number.',
            ),
            RepsiTextField(
              label: 'Business email (optional)',
              hintText: 'hello@yourgym.com',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                final s = v?.trim() ?? '';
                return s.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s) ? null : 'Enter a valid email.';
              },
            ),
          ),
          const SizedBox(height: 16),
          RepsiTextField(
            label: 'Address',
            hintText: 'Building, street, area',
            controller: _address,
            textCapitalization: TextCapitalization.words,
            validator: (v) => (v == null || v.trim().length < 3) ? 'Enter your gym\'s address.' : null,
          ),
          const SizedBox(height: 16),
          pair(
            RepsiTextField(
              label: 'City',
              controller: _city,
              textCapitalization: TextCapitalization.words,
              validator: (v) => required(v, 'city'),
            ),
            pair(
              RepsiTextField(label: 'State (optional)', controller: _region, textCapitalization: TextCapitalization.words),
              RepsiTextField(label: 'PIN code (optional)', controller: _postal, keyboardType: TextInputType.number),
            ),
          ),
          _actions(
            primary: _state?.hasWorkspace == true ? 'Save and continue' : 'Create my gym',
            onPrimary: _saveGym,
            onBack: () => _go(_Step.welcome),
          ),
        ],
      ),
    );
  }

  Widget _hours() {
    final p = context.palette;
    Widget timeButton(TimeOfDay t, ValueChanged<TimeOfDay> set) => OutlinedButton.icon(
          onPressed: () async {
            final picked = await showTimePicker(context: context, initialTime: t);
            if (picked != null) setState(() => set(picked));
          },
          icon: const Icon(LucideIcons.clock, size: 16),
          label: Text(t.format(context)),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: p.text,
            side: BorderSide(color: p.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
    Widget row(String label, Widget trailing) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.border)),
          child: Row(children: [
            Expanded(child: Text(label, style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text))),
            trailing,
          ]),
        );
    Widget dropdown<T>(String label, T value, List<(T, String)> items, ValueChanged<T> onChanged) => DropdownButtonFormField<T>(
          initialValue: value,
          decoration: InputDecoration(labelText: label),
          items: [for (final (v, l) in items) DropdownMenuItem(value: v, child: Text(l))],
          onChanged: (v) => v == null ? null : setState(() => onChanged(v)),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Opening hours & region', 'Used for attendance, reminders and billing. Holidays and per-day hours can be added later.'),
        row('Monday – Saturday', Wrap(spacing: 8, children: [
          timeButton(_weekOpen, (t) => _weekOpen = t),
          timeButton(_weekClose, (t) => _weekClose = t),
        ])),
        const SizedBox(height: 10),
        row(
          'Sunday',
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (_sundayOpen) ...[timeButton(_sunOpen, (t) => _sunOpen = t), timeButton(_sunClose, (t) => _sunClose = t)],
            Text(_sundayOpen ? 'Open' : 'Closed', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
            Switch(value: _sundayOpen, onChanged: (v) => setState(() => _sundayOpen = v)),
          ]),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(builder: (context, c) {
          final tz = dropdown<String>('Time zone', _timezone, _timezones, (v) => _timezone = v);
          final cur = dropdown<String>('Currency', _currency, [for (final c in _currencies) (c, c)], (v) => _currency = v);
          return c.maxWidth >= 480
              ? Row(children: [Expanded(flex: 3, child: tz), const SizedBox(width: 14), Expanded(flex: 2, child: cur)])
              : Column(children: [tz, const SizedBox(height: 16), cur]);
        }),
        _actions(primary: 'Save and continue', onPrimary: _saveHours, onBack: () => _go(_Step.gym)),
      ],
    );
  }

  Widget _brand() {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Add your logo', 'Optional. It appears on your members\' app, receipts and gym pass.'),
        Row(
          children: [
            Container(
              width: 96,
              height: 96,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
              ),
              child: _logoUrl != null
                  ? Image.network(_logoUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(LucideIcons.image, color: p.textMuted))
                  : Icon(LucideIcons.image, color: p.textMuted, size: 30),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RepsiButton(
                    text: _logoUrl == null ? 'Upload logo' : 'Replace logo',
                    variant: RepsiButtonVariant.outline,
                    leadingIcon: Icon(LucideIcons.upload, size: 16, color: p.text),
                    onPressed: _busy ? null : _pickLogo,
                  ),
                  const SizedBox(height: 8),
                  Text('Square PNG or JPG, up to 2 MB.', style: AppTypography.caption.copyWith(color: p.textMuted)),
                ],
              ),
            ),
          ],
        ),
        _actions(
          primary: 'Continue',
          onPrimary: () => _go(_Step.launch),
          onBack: () => _go(_Step.hours),
          secondary: _logoUrl == null ? 'Skip for now' : null,
          onSecondary: () => _go(_Step.launch),
        ),
      ],
    );
  }

  Widget _launchStep() {
    final p = context.palette;
    final profile = _state?.profile ?? const {};
    Widget line(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Icon(icon, size: 18, color: p.textMuted),
            const SizedBox(width: 12),
            SizedBox(width: 120, child: Text(label, style: AppTypography.bodySmall.copyWith(color: p.textSecondary))),
            Expanded(child: Text(value, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600))),
          ]),
        );
    final address = [profile['address_line1'], profile['city']].where((e) => e != null && '$e'.isNotEmpty).join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Ready to open your gym', 'Your free trial starts now. Next on your dashboard: add membership plans and your first members.'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.border)),
          child: Column(children: [
            line(LucideIcons.building2, 'Gym', '${profile['name'] ?? _name.text}'),
            Divider(height: 1, color: p.border),
            line(LucideIcons.mapPin, 'Address', address.isEmpty ? '—' : address),
            Divider(height: 1, color: p.border),
            line(LucideIcons.clock, 'Mon – Sat', '${_weekOpen.format(context)} – ${_weekClose.format(context)}'),
            Divider(height: 1, color: p.border),
            line(LucideIcons.globe, 'Region', '$_timezone · $_currency'),
          ]),
        ),
        _actions(primary: 'Open my dashboard', onPrimary: _launch, onBack: () => _go(_Step.brand)),
      ],
    );
  }
}

/// Fades each step in; instant with reduced motion.
class _StepBody extends StatelessWidget {
  final Widget child;
  const _StepBody({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) =>
          Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child)),
      child: child,
    );
  }
}

class _StepRail extends StatelessWidget {
  final List<String> steps;
  final int current;
  final String? gymName;
  const _StepRail({required this.steps, required this.current, this.gymName});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 320,
      color: AppColors.ink,
      padding: const EdgeInsets.fromLTRB(36, 36, 36, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RepsiWhiteLogo(height: 26),
          const SizedBox(height: 48),
          Text('GYM SETUP',
              style: AppTypography.caption.copyWith(color: AppColors.primaryBright, letterSpacing: 1, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            gymName?.isNotEmpty == true ? gymName! : 'Your gym',
            style: AppTypography.heading.copyWith(color: AppColors.inkText, fontSize: 22),
          ),
          const SizedBox(height: 32),
          for (var i = 0; i < steps.length; i++)
            _RailStep(index: i, label: steps[i], state: i < current ? 1 : (i == current ? 0 : -1), last: i == steps.length - 1),
          const Spacer(),
          Text(
            'Progress is saved after every step. Come back any time.',
            style: AppTypography.caption.copyWith(color: AppColors.inkTextSecondary, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _RailStep extends StatelessWidget {
  final int index;
  final String label;
  final int state; // 1 done, 0 current, -1 upcoming
  final bool last;
  const _RailStep({required this.index, required this.label, required this.state, required this.last});

  @override
  Widget build(BuildContext context) {
    final active = state >= 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: state == 1 ? AppColors.primary : Colors.transparent,
              border: Border.all(color: active ? AppColors.primary : AppColors.inkBorder, width: 1.5),
            ),
            child: state == 1
                ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                : Text('${index + 1}',
                    style: AppTypography.caption.copyWith(
                        color: active ? AppColors.primaryBright : AppColors.inkTextSecondary, fontWeight: FontWeight.w700)),
          ),
          if (!last) Container(width: 1.5, height: 28, color: state == 1 ? AppColors.primary : AppColors.inkBorder),
        ]),
        const SizedBox(width: 14),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            label,
            style: AppTypography.body.copyWith(
              color: state == 0 ? AppColors.inkText : AppColors.inkTextSecondary,
              fontWeight: state == 0 ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _MobileProgress extends StatelessWidget {
  final int current;
  final int count;
  final String title;
  const _MobileProgress({required this.current, required this.count, required this.title});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            RepsiWhiteLogo(height: 20, color: p.text),
            const Spacer(),
            Text('Step ${current + 1} of $count · $title', style: AppTypography.caption.copyWith(color: p.textSecondary)),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (current + 1) / count),
              duration: const Duration(milliseconds: 300),
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 4,
                backgroundColor: p.border,
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
