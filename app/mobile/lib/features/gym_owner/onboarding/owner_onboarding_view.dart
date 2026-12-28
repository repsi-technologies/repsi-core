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
import '../../gym_admin/data/member_sections.dart';
import '../../gym_admin/views/invite_by_rep_id_view.dart';
import 'owner_onboarding_api.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/money.dart';
import '../../auth/widgets/country_dial_code_picker.dart';

enum _Step { welcome, verify, gym, hours, plans, team, sections, payments, brand, launch }

/// Features an owner can pick at setup. Keys match `GYM_FEATURES` on the server.
const gymFeatureOptions = <(String, IconData, String)>[
  ('members', LucideIcons.users, 'Members'),
  ('memberships', LucideIcons.idCard, 'Memberships & renewals'),
  ('payments', LucideIcons.wallet, 'Payments & dues'),
  ('attendance', LucideIcons.qrCode, 'QR check-ins'),
  ('trainers', LucideIcons.userCheck, 'Trainers'),
  ('classes', LucideIcons.calendarDays, 'Classes & bookings'),
  ('workouts', LucideIcons.dumbbell, 'Workout plans'),
  ('nutrition', LucideIcons.apple, 'Diet plans'),
  ('whatsapp', LucideIcons.messageCircle, 'WhatsApp reminders'),
  ('shop', LucideIcons.shoppingBag, 'Shop'),
  ('website', LucideIcons.globe, 'Website'),
  ('leads', LucideIcons.userPlus, 'Leads'),
  ('analytics', LucideIcons.chartColumn, 'Reports & analytics'),
  ('ai_coach', LucideIcons.sparkles, 'AI coach'),
];

/// Gym owner setup, separate from personal onboarding: never asks fitness questions.
///
/// welcome → verify the owner's mobile (WhatsApp OTP) and email → gym details (creates the gym)
/// → hours & region → membership plans → trainers & features → member sections → payment details
/// → logo → launch.
/// Every step saves to the server, so a refresh, another device or a later sign-in resumes where
/// the owner stopped. The business phone is the owner's verified mobile: no unverified numbers.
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

  // Verify
  final _ownerPhone = TextEditingController();
  final _phoneCode = TextEditingController();
  final _emailCode = TextEditingController();
  bool _phoneSent = false;
  bool _emailSent = false;

  // Plans
  List<Map<String, dynamic>> _plans = const [];
  final _planName = TextEditingController(text: 'Monthly');
  final _planPrice = TextEditingController();
  int _planMonths = 1;

  // Team & features
  int _trainers = 0;
  Set<String> _features = {'members', 'memberships', 'payments', 'attendance'};
  bool _setupLoaded = false;
  final _trainerRepId = TextEditingController();
  final List<String> _invitedTrainers = [];

  // Member sections (groups like "Day scholar 18-21" that members are filed under)
  List<MemberSection> _sections = MemberSection.builtins;
  final _sectionName = TextEditingController();
  final _sectionFee = TextEditingController();
  bool _sectionFree = false;

  // Payments
  final _payForm = GlobalKey<FormState>();
  final _upiId = TextEditingController();
  final _upiName = TextEditingController();
  final _upiPhone = TextEditingController();
  final _bankHolder = TextEditingController();
  final _bankName = TextEditingController();
  final _bankAccount = TextEditingController();
  final _bankIfsc = TextEditingController();
  String? _qrName;
  List<int>? _qrPreview;
  bool _paymentsLoaded = false;

  static const _gymTypes = ['Gym', 'Fitness studio', 'CrossFit box', 'Yoga studio', 'Martial arts', 'Sports club'];
  static const _timezones = [
    ('Asia/Kolkata', 'India'),
    ('Asia/Dubai', 'UAE, Oman'),
    ('Asia/Riyadh', 'Saudi Arabia, Kuwait'),
    ('Asia/Qatar', 'Qatar, Bahrain'),
    ('Asia/Colombo', 'Sri Lanka'),
    ('Asia/Kathmandu', 'Nepal'),
    ('Asia/Dhaka', 'Bangladesh'),
    ('Asia/Jakarta', 'Indonesia (Jakarta)'),
    ('Asia/Singapore', 'Singapore, Malaysia'),
    ('Asia/Manila', 'Philippines'),
    ('Asia/Tokyo', 'Japan'),
    ('Australia/Perth', 'Australia (Perth)'),
    ('Australia/Brisbane', 'Australia (Brisbane)'),
    ('Australia/Sydney', 'Australia (Sydney)'),
    ('Pacific/Auckland', 'New Zealand'),
    ('Africa/Johannesburg', 'South Africa'),
    ('Europe/London', 'United Kingdom'),
    ('Europe/Dublin', 'Ireland'),
    ('Europe/Paris', 'France'),
    ('Europe/Berlin', 'Germany'),
    ('America/New_York', 'US and Canada, Eastern'),
    ('America/Chicago', 'US and Canada, Central'),
    ('America/Denver', 'US and Canada, Mountain'),
    ('America/Los_Angeles', 'US and Canada, Pacific'),
  ];

  /// Where a business in this country most likely is: (time zone, currency). Both can be changed.
  static const _regions = {
    'IN': ('Asia/Kolkata', 'INR'), 'AE': ('Asia/Dubai', 'AED'), 'US': ('America/New_York', 'USD'),
    'GB': ('Europe/London', 'GBP'), 'SG': ('Asia/Singapore', 'SGD'), 'SA': ('Asia/Riyadh', 'SAR'),
    'AU': ('Australia/Sydney', 'AUD'), 'CA': ('America/New_York', 'CAD'), 'KW': ('Asia/Riyadh', 'USD'),
    'QA': ('Asia/Qatar', 'QAR'), 'OM': ('Asia/Dubai', 'USD'), 'BH': ('Asia/Qatar', 'USD'),
    'MY': ('Asia/Singapore', 'MYR'), 'DE': ('Europe/Berlin', 'EUR'), 'FR': ('Europe/Paris', 'EUR'),
    'ZA': ('Africa/Johannesburg', 'ZAR'), 'NZ': ('Pacific/Auckland', 'NZD'), 'LK': ('Asia/Colombo', 'LKR'),
    'BD': ('Asia/Dhaka', 'USD'), 'NP': ('Asia/Kathmandu', 'USD'), 'PH': ('Asia/Manila', 'USD'),
    'ID': ('Asia/Jakarta', 'USD'), 'IE': ('Europe/Dublin', 'EUR'), 'JP': ('Asia/Tokyo', 'USD'),
  };

  CountryInfo _country = kSupportedCountries.first;
  bool get _inIndia => _country.code == 'IN';

  void _setCountry(CountryInfo c) {
    _country = c;
    if (_regions[c.code] case (final zone, final money)) {
      _timezone = zone;
      _currency = money;
      Money.use(money);
    }
  }
  static final _currencies = [for (final c in Money.currencies) c.$1];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _email,
      _address,
      _city,
      _region,
      _postal,
      _ownerPhone,
      _phoneCode,
      _emailCode,
      _planName,
      _planPrice,
      _upiId,
      _upiName,
      _upiPhone,
      _bankHolder,
      _bankName,
      _bankAccount,
      _bankIfsc,
      _sectionName,
      _sectionFee,
      _trainerRepId,
    ]) {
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
    // The business phone is always the owner's verified mobile.
    final known = (s.user['phone'] ?? user?.phone ?? p['phone'] ?? '').toString();
    if (known.isNotEmpty) {
      final from = splitPhone(known, fallback: _country).$1;
      if (from.code != _country.code) _setCountry(from);
    }
    final verified = s.phoneVerified ? _national(s.user['phone']?.toString() ?? '') : '';
    if (verified.isNotEmpty) {
      _phone.text = verified;
    } else if (_phone.text.isEmpty) {
      _phone.text = _national(pick('phone', s.user['phone']?.toString() ?? user?.phone));
    }
    if (_ownerPhone.text.isEmpty) _ownerPhone.text = _national(s.user['phone']?.toString() ?? user?.phone ?? '');
    if (!_setupLoaded && s.trainersNeeded != null) {
      _setupLoaded = true;
      _trainers = s.trainersNeeded!;
      if (s.features.isNotEmpty) _features = s.features.toSet();
    }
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
            : !s.contactVerified
                ? _Step.verify
                : !s.businessDone
                    ? _Step.gym
                    : !s.preferencesDone
                        ? _Step.hours
                        : s.trainersNeeded == null
                            ? _Step.plans
                            : _Step.launch;
      }
    });
    if (resume && _step == _Step.plans) _loadPlans();
  }

  String _national(String value) => splitPhone(value, fallback: _country).$2;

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

  Future<void> _refreshState() async {
    final s = await ref.read(ownerOnboardingApiProvider).state();
    if (mounted) _apply(s);
  }

  Future<void> _sendPhoneCode() async {
    final phone = _ownerPhone.text.trim();
    final problem = phoneProblem(_country, phone);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    await _run(() async {
      await ref.read(ownerOnboardingApiProvider).requestPhoneOtp(phone, _country.code);
      if (mounted) setState(() => _phoneSent = true);
    });
  }

  Future<void> _verifyPhone() async {
    final code = _phoneCode.text.trim();
    if (code.length < 4) {
      setState(() => _error = 'Enter the code we sent on WhatsApp.');
      return;
    }
    await _run(() async {
      await ref.read(ownerOnboardingApiProvider).verifyPhone(_ownerPhone.text.trim(), code, _country.code);
      _phone.text = _ownerPhone.text.trim();
      _phoneCode.clear();
      _phoneSent = false;
      await _refreshState();
    });
  }

  Future<void> _sendEmailCode() async {
    await _run(() async {
      await ref.read(ownerOnboardingApiProvider).requestEmailOtp();
      if (mounted) setState(() => _emailSent = true);
    });
  }

  Future<void> _verifyEmail() async {
    final code = _emailCode.text.trim();
    if (code.length < 4) {
      setState(() => _error = 'Enter the code we emailed you.');
      return;
    }
    await _run(() async {
      await ref.read(ownerOnboardingApiProvider).verifyEmail(code);
      _emailCode.clear();
      _emailSent = false;
      await _refreshState();
    });
  }

  Future<void> _loadPlans() async {
    try {
      final plans = await ref.read(ownerOnboardingApiProvider).plans();
      if (mounted) setState(() => _plans = plans.where((p) => p['is_active'] != false).toList());
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    }
  }

  void _toPlans() {
    _go(_Step.plans);
    _loadPlans();
  }

  Future<void> _addPlan() async {
    final name = _planName.text.trim();
    final price = double.tryParse(_planPrice.text.trim());
    if (name.length < 2) {
      setState(() => _error = 'Give the plan a name, e.g. Monthly.');
      return;
    }
    if (price == null || price < 0) {
      setState(() => _error = 'Enter the plan price.');
      return;
    }
    await _run(() async {
      await ref.read(ownerOnboardingApiProvider).createPlan(name, _planMonths, price);
      _planName.clear();
      _planPrice.clear();
      await _loadPlans();
    });
  }

  Future<void> _removePlan(String id) => _run(() async {
        await ref.read(ownerOnboardingApiProvider).archivePlan(id);
        await _loadPlans();
      });

  Future<void> _saveSetup() async {
    if (_features.isEmpty) {
      setState(() => _error = 'Pick at least one feature.');
      return;
    }
    final features = [
      for (final f in gymFeatureOptions)
        if (_features.contains(f.$1)) f.$1
    ];
    await _run(() async {
      final s = await ref.read(ownerOnboardingApiProvider).saveSetup(features, _trainers);
      if (!mounted) return;
      _apply(s);
      _toSections();
    });
  }

  /// Invites a trainer by Repsi ID (same call as Invite a trainer); they join after accepting.
  Future<void> _inviteTrainer() async {
    final id = _trainerRepId.text.trim().toUpperCase();
    if (!RegExp(r'^REP[A-Z0-9]{4,}$').hasMatch(id)) {
      setState(() => _error = 'Enter the Repsi ID from their profile, e.g. REP7K2M9Q.');
      return;
    }
    await _run(() async {
      final name = await ref.read(ownerOnboardingApiProvider).inviteTrainer(id);
      if (!mounted) return;
      setState(() {
        _invitedTrainers.add(name ?? id);
        _trainerRepId.clear();
      });
    });
  }

  Future<void> _loadSections() async {
    try {
      final list = await ref.read(memberSectionsApiProvider).list();
      if (mounted) setState(() => _sections = list);
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    }
  }

  void _toSections() {
    _go(_Step.sections);
    _loadSections();
  }

  Future<void> _addSection([String? label, bool? free]) async {
    final name = (label ?? _sectionName.text).trim();
    if (name.length < 2) {
      setState(() => _error = 'Give the section a name, e.g. Day scholar 18-21.');
      return;
    }
    if (_sections.any((s) => s.label.toLowerCase() == name.toLowerCase())) {
      setState(() => _error = '"$name" is already a section.');
      return;
    }
    final noFee = free ?? _sectionFree;
    // Quick-add chips don't carry the typed fee; the fee can be set by tapping the chip.
    final fee = label == null && !noFee ? double.tryParse(_sectionFee.text.trim()) : null;
    if (label == null && !noFee && _sectionFee.text.trim().isNotEmpty && (fee == null || fee < 0)) {
      setState(() => _error = 'Enter the monthly fee as a number, or leave it empty to use the plan price.');
      return;
    }
    await _run(() async {
      await ref.read(memberSectionsApiProvider).create(name, feeExempt: noFee, feeAmount: fee);
      if (label == null) {
        _sectionName.clear();
        _sectionFee.clear();
      }
      _sectionFree = false;
      await _loadSections();
    });
  }

  static String _rupees(double v) => v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 2);

  /// Monthly fee for a section (built-ins too): replaces the plan price when someone is approved
  /// into it. Empty = the plan price applies.
  Future<void> _setSectionFee(MemberSection s) async {
    final ctrl = TextEditingController(text: s.feeAmount == null ? '' : _rupees(s.feeAmount!));
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${s.label}: monthly fee'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Monthly fee (${Money.unit})',
            hintText: 'Empty = plan price',
            helperText: '${Money.format(500)} a month on a 3-month plan bills ${Money.format(1500)}.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null) return;
    final fee = result.isEmpty ? null : double.tryParse(result);
    if (result.isNotEmpty && (fee == null || fee < 0)) {
      setState(() => _error = 'Enter the monthly fee as a number, or leave it empty to use the plan price.');
      return;
    }
    await _run(() async {
      await ref.read(memberSectionsApiProvider).update(s.key, feeAmount: fee, clearFee: fee == null);
      await _loadSections();
    });
  }

  Future<void> _removeSection(MemberSection s) => _run(() async {
        await ref.read(memberSectionsApiProvider).update(s.key, isActive: false);
        await _loadSections();
      });

  Future<void> _toPayments() async {
    _go(_Step.payments);
    if (_paymentsLoaded) return;
    try {
      final s = await ref.read(ownerOnboardingApiProvider).paymentSettings();
      if (!mounted) return;
      String v(String k) => s[k]?.toString() ?? '';
      setState(() {
        _paymentsLoaded = true;
        if (_upiId.text.isEmpty) _upiId.text = v('upi_id');
        if (_upiName.text.isEmpty) _upiName.text = v('upi_name').isEmpty ? _name.text.trim() : v('upi_name');
        if (_upiPhone.text.isEmpty) _upiPhone.text = _national(v('phone_number'));
        if (_bankHolder.text.isEmpty) _bankHolder.text = v('bank_account_name');
        if (_bankName.text.isEmpty) _bankName.text = v('bank_name');
        if (_bankAccount.text.isEmpty) _bankAccount.text = v('bank_account_number');
        if (_bankIfsc.text.isEmpty) _bankIfsc.text = v('bank_ifsc');
        _qrName ??= v('qr_filename').isEmpty ? (v('qr_image_url').isEmpty ? null : 'QR code') : v('qr_filename');
      });
    } catch (_) {
      // Nothing saved yet; the form starts empty.
    }
  }

  Future<void> _pickQr() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200, imageQuality: 92);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    await _run(() async {
      await ref.read(ownerOnboardingApiProvider).uploadPaymentQr(bytes, file.name);
      if (mounted) {
        setState(() {
          _qrName = file.name;
          _qrPreview = bytes;
        });
      }
    });
  }

  Future<void> _savePayments() async {
    if (!_payForm.currentState!.validate()) return;
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final hasUpi = t(_upiId) != null;
    final hasPhone = t(_upiPhone) != null;
    final hasBank = t(_bankAccount) != null;
    if (!hasUpi && !hasPhone && !hasBank && _qrName == null) {
      setState(() => _error = _inIndia
          ? 'Add at least one way for members to pay you: UPI ID, UPI number, QR code or bank account.'
          : 'Add at least one way for members to pay you: a payment QR code or bank account.');
      return;
    }
    await _run(() async {
      await ref.read(ownerOnboardingApiProvider).savePaymentSettings({
        'upi_enabled': hasUpi,
        'upi_id': t(_upiId),
        'upi_name': t(_upiName),
        'phone_enabled': hasPhone,
        'phone_number': t(_upiPhone),
        'phone_name': t(_upiName),
        'qr_enabled': _qrName != null,
        'bank_enabled': hasBank,
        'bank_account_name': t(_bankHolder),
        'bank_name': t(_bankName),
        'bank_account_number': t(_bankAccount),
        'bank_ifsc': t(_bankIfsc)?.toUpperCase(),
      });
      if (mounted) _go(_Step.brand);
    });
  }

  Future<void> _saveGym() async {
    if (_state?.contactVerified != true) {
      _go(_Step.verify);
      setState(() => _error = 'Verify your mobile number first.');
      return;
    }
    if (!_gymForm.currentState!.validate()) return;
    await _run(() async {
      final result = await ref.read(ownerOnboardingApiProvider).saveBusiness({
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'phone_country': _country.code,
        if (_email.text.trim().isNotEmpty) 'business_email': _email.text.trim(),
        if (_gymType != null) 'gym_type': _gymType,
        'address_line1': _address.text.trim(),
        'city': _city.text.trim(),
        if (_region.text.trim().isNotEmpty) 'state': _region.text.trim(),
        if (_postal.text.trim().isNotEmpty) 'postal_code': _postal.text.trim(),
        'country_code': _country.code,
        'country': _country.name,
      });
      // The token is now scoped to the new gym (role OWNER, setup unfinished).
      await ref.read(authProvider.notifier).adoptSession(result.session);
      if (!mounted) return;
      _apply(result.state);
      _go(_Step.hours);
    });
  }

  Future<void> _saveHours() async {
    if (_hhmm(_weekOpen).compareTo(_hhmm(_weekClose)) >= 0 || (_sundayOpen && _hhmm(_sunOpen).compareTo(_hhmm(_sunClose)) >= 0)) {
      setState(() => _error = 'Closing time must be after opening time.');
      return;
    }
    Map<String, dynamic> open(TimeOfDay a, TimeOfDay b) => {'closed': false, 'open': _hhmm(a), 'close': _hhmm(b)};
    await _run(() async {
      final s = await ref.read(ownerOnboardingApiProvider).savePreferences({
        'timezone': _timezone,
        'currency': _currency,
        'locale': _inIndia ? 'en-IN' : 'en',
        'opening_hours': {
          for (final d in const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat']) d: open(_weekOpen, _weekClose),
          'sun': _sundayOpen ? open(_sunOpen, _sunClose) : {'closed': true},
        },
        'closed_dates': const [],
      });
      if (!mounted) return;
      _apply(s);
      _toPlans();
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
    _Step.verify: 'Verify contact',
    _Step.gym: 'Business details',
    _Step.hours: 'Hours & region',
    _Step.plans: 'Membership plans',
    _Step.team: 'Trainers & features',
    _Step.sections: 'Member sections',
    _Step.payments: 'Payment details',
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
              _Step.verify => _verify(),
              _Step.gym => _gym(),
              _Step.hours => _hours(),
              _Step.plans => _plansStep(),
              _Step.team => _teamStep(),
              _Step.sections => _sectionsStep(),
              _Step.payments => _paymentsStep(),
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

  Widget _actions(
      {required String primary, required VoidCallback? onPrimary, VoidCallback? onBack, String? secondary, VoidCallback? onSecondary}) {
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
      (LucideIcons.qrCode, 'Check-ins', 'QR check-in and a join code for new members.'),
      (LucideIcons.dumbbell, 'Trainers & workouts', 'Assign trainers, plans and track progress.'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(first.isEmpty ? 'Let\'s set up your business' : 'Let\'s set up your business, $first',
            'Verify your number, add your business, plans, trainers, the features you want and how members pay you. Everything can be changed later in Settings.'),
        for (final (icon, title, body) in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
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
        _actions(
          primary: 'Start setup',
          onPrimary: () => _go(_state?.contactVerified == true ? _Step.gym : _Step.verify),
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: () => SignOutDialog.show(context),
            child: Text('Not setting up a business? Sign out', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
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
          _heading('Tell us about your business', 'Shown on invoices, receipts and your members\' app.'),
          RepsiTextField(
            label: 'Business name',
            hintText: 'e.g. Apex Fitness',
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (v) => required(v, 'business name'),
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
              hintText: _country.sample,
              controller: _phone,
              enabled: _state?.phoneVerified != true,
              suffixIcon: _state?.phoneVerified == true ? const Icon(LucideIcons.badgeCheck, size: 18, color: AppColors.success) : null,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(_country.maxLength)],
              validator: (v) => phoneProblem(_country, v?.trim() ?? ''),
            ),
            RepsiTextField(
              label: 'Business email (optional)',
              hintText: 'hello@yourbusiness.com',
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
            validator: (v) => (v == null || v.trim().length < 3) ? 'Enter the address.' : null,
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
              RepsiTextField(
                  label: _inIndia ? 'PIN code (optional)' : 'Postcode (optional)',
                  controller: _postal,
                  keyboardType: _inIndia ? TextInputType.number : TextInputType.text),
            ),
          ),
          _actions(
            primary: _state?.hasWorkspace == true ? 'Save and continue' : 'Create my business',
            onPrimary: _saveGym,
            onBack: () => _go(_Step.verify),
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
          ),
        );
    Widget row(String label, Widget trailing) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: p.cardBorder),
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
        row(
            'Monday – Saturday',
            Wrap(spacing: 8, children: [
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
          final cur = dropdown<String>('Currency', _currency, [for (final (c, name) in Money.currencies) (c, '$c · $name')], (v) {
            _currency = v;
            Money.use(v);
          });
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
        _heading('Add your logo', 'Optional. It appears on your members\' app, receipts and check-in pass.'),
        Row(
          children: [
            Container(
              width: 96,
              height: 96,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                border: p.cardBorder,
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
          onBack: () => _toPayments(),
          secondary: _logoUrl == null ? 'Skip for now' : null,
          onSecondary: () => _go(_Step.launch),
        ),
      ],
    );
  }

  Widget _card({required IconData icon, required String title, required Widget child, bool done = false}) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: done ? AppColors.success.withValues(alpha: 0.5) : p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(icon, size: 18, color: p.textSecondary),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: p.text))),
            if (done) const _VerifiedChip(),
          ]),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _otpRow(TextEditingController code, String label, VoidCallback onVerify, VoidCallback onResend) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepsiTextField(
          label: label,
          hintText: '6-digit code',
          controller: code,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
        ),
        const SizedBox(height: 12),
        Row(children: [
          RepsiButton(text: 'Verify', isLoading: _busy, onPressed: _busy ? null : onVerify),
          const SizedBox(width: 8),
          TextButton(onPressed: _busy ? null : onResend, child: const Text('Resend code')),
        ]),
      ],
    );
  }

  Widget _verify() {
    final p = context.palette;
    final s = _state;
    final phoneOk = s?.phoneVerified == true;
    final email = s?.email ?? '';
    final emailOk = email.isEmpty || s?.emailVerified == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Verify your contact details',
            'Members and Repsi reach you on this number, so we confirm it with a WhatsApp code. No unverified numbers.'),
        _card(
          icon: LucideIcons.smartphone,
          title: 'Mobile number (WhatsApp)',
          done: phoneOk,
          child: phoneOk
              ? Text('${_country.dialCode} ${_national(s?.user['phone']?.toString() ?? '')}',
                  style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RepsiTextField(
                      label: 'Your mobile number',
                      hintText: _country.sample,
                      controller: _ownerPhone,
                      enabled: !_phoneSent,
                      keyboardType: TextInputType.phone,
                      prefixIcon: CountryDialCodePicker(
                        selected: _country,
                        enabled: !_phoneSent && _state?.hasWorkspace != true,
                        onSelect: (c) => setState(() => _setCountry(c)),
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(_country.maxLength),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (!_phoneSent)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: RepsiButton(
                          text: 'Send WhatsApp code',
                          isLoading: _busy,
                          leadingIcon: const Icon(LucideIcons.messageCircle, size: 16, color: Colors.white),
                          onPressed: _busy ? null : _sendPhoneCode,
                        ),
                      )
                    else ...[
                      Text('We sent a code to ${_country.dialCode} ${_ownerPhone.text} on WhatsApp.',
                          style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                      TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                        onPressed: _busy ? null : () => setState(() => _phoneSent = false),
                        child: const Text('Change number'),
                      ),
                      _otpRow(_phoneCode, 'WhatsApp code', _verifyPhone, _sendPhoneCode),
                    ],
                  ],
                ),
        ),
        if (email.isNotEmpty) ...[
          const SizedBox(height: 14),
          _card(
            icon: LucideIcons.mail,
            title: 'Email',
            done: emailOk,
            child: emailOk
                ? Text(email, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(email, style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 12),
                      if (!_emailSent)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: RepsiButton(
                            text: 'Email me a code',
                            variant: RepsiButtonVariant.outline,
                            isLoading: _busy,
                            onPressed: _busy ? null : _sendEmailCode,
                          ),
                        )
                      else
                        _otpRow(_emailCode, 'Email code', _verifyEmail, _sendEmailCode),
                    ],
                  ),
          ),
        ],
        _actions(
          primary: 'Continue',
          onPrimary: s?.contactVerified == true ? () => _go(_Step.gym) : null,
          onBack: () => _go(_Step.welcome),
        ),
      ],
    );
  }

  Widget _plansStep() {
    final p = context.palette;
    const durations = [(1, 'Monthly'), (3, 'Quarterly'), (6, 'Half-yearly'), (12, 'Yearly')];
    String months(int m) => m == 1 ? '1 month' : '$m months';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Your membership plans', 'Add every plan you sell. Members pick from these when they join, and renewals use them.'),
        if (_plans.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusCard)),
            child: Text('No plans yet. Add at least one below.', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
          )
        else
          for (final plan in _plans)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
              decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: p.cardBorder),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${plan['name']}', style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                    Text(months((plan['duration_months'] as num?)?.toInt() ?? 1),
                        style: AppTypography.caption.copyWith(color: p.textSecondary)),
                  ]),
                ),
                Text('$_currency ${((plan['price'] as num?) ?? 0).toStringAsFixed(0)}',
                    style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: p.text)),
                IconButton(
                  tooltip: 'Remove ${plan['name']}',
                  onPressed: _busy ? null : () => _removePlan('${plan['id']}'),
                  icon: Icon(LucideIcons.trash2, size: 18, color: p.textMuted),
                ),
              ]),
            ),
        const SizedBox(height: 18),
        _card(
          icon: LucideIcons.plus,
          title: 'Add a plan',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (m, label) in durations)
                  ChoiceChip(
                    label: Text(label),
                    selected: _planMonths == m,
                    onSelected: (_) => setState(() {
                      final previous = durations.firstWhere((d) => d.$1 == _planMonths).$2;
                      if (_planName.text.trim().isEmpty || _planName.text.trim() == previous) _planName.text = label;
                      _planMonths = m;
                    }),
                  ),
              ]),
              const SizedBox(height: 14),
              LayoutBuilder(builder: (context, c) {
                final name = RepsiTextField(
                  label: 'Plan name',
                  hintText: 'e.g. Monthly, Student, Couple',
                  controller: _planName,
                  textCapitalization: TextCapitalization.words,
                );
                final price = RepsiTextField(
                  label: 'Price ($_currency)',
                  hintText: '1000',
                  controller: _planPrice,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                );
                return c.maxWidth >= 420
                    ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 3, child: name),
                        const SizedBox(width: 12),
                        Expanded(flex: 2, child: price),
                      ])
                    : Column(children: [name, const SizedBox(height: 12), price]);
              }),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: RepsiButton(
                  text: 'Add plan',
                  variant: RepsiButtonVariant.outline,
                  leadingIcon: Icon(LucideIcons.plus, size: 16, color: p.text),
                  onPressed: _busy ? null : _addPlan,
                ),
              ),
            ],
          ),
        ),
        _actions(
          primary: 'Continue',
          onPrimary: _plans.isEmpty ? null : () => _go(_Step.team),
          onBack: () => _go(_Step.hours),
        ),
      ],
    );
  }

  Widget _teamStep() {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Trainers & features', 'Tell us how you run it. We switch on only what you pick; you can change it later.'),
        _card(
          icon: LucideIcons.userCheck,
          title: 'How many trainers do you need?',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('No trainers'),
                selected: _trainers == 0,
                onSelected: (_) => setState(() {
                  _trainers = 0;
                  _features.remove('trainers');
                }),
              ),
              for (final n in const [1, 2, 3, 5])
                ChoiceChip(
                  label: Text(n == 5 ? '5+' : '$n'),
                  selected: n == 5 ? _trainers >= 5 : _trainers == n,
                  onSelected: (_) => setState(() {
                    _trainers = n;
                    _features.add('trainers');
                  }),
                ),
              if (_trainers >= 5)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: 'Fewer trainers',
                    onPressed: _trainers > 5 ? () => setState(() => _trainers--) : null,
                    icon: const Icon(LucideIcons.minus, size: 18),
                  ),
                  Text('$_trainers', style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: p.text)),
                  IconButton(
                    tooltip: 'More trainers',
                    onPressed: _trainers < 500 ? () => setState(() => _trainers++) : null,
                    icon: const Icon(LucideIcons.plus, size: 18),
                  ),
                ]),
            ],
          ),
        ),
        if (_trainers > 0) ...[
          const SizedBox(height: 14),
          _card(
            icon: LucideIcons.userPlus,
            title: 'Invite your trainers now (optional)',
            done: _invitedTrainers.isNotEmpty,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Enter the Repsi ID from their Repsi profile. They join as your trainer once they accept.',
                  style: AppTypography.caption.copyWith(color: p.textMuted),
                ),
                const SizedBox(height: 10),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: RepsiTextField(
                      label: 'Trainer Repsi ID',
                      hintText: 'REP7K2M9Q',
                      controller: _trainerRepId,
                      textCapitalization: TextCapitalization.characters,
                    ),
                  ),
                  const SizedBox(width: 8),
                  RepsiButton(
                    text: 'Invite',
                    variant: RepsiButtonVariant.outline,
                    onPressed: _busy ? null : _inviteTrainer,
                  ),
                ]),
                if (_invitedTrainers.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final n in _invitedTrainers)
                      Chip(avatar: const Icon(LucideIcons.mailCheck, size: 14), label: Text('$n · invited')),
                  ]),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => const InviteByRepIdView(role: 'trainer'))),
                    icon: const Icon(LucideIcons.scanLine, size: 16),
                    label: const Text('Scan their Repsi ID QR instead'),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        _card(
          icon: LucideIcons.layoutGrid,
          title: 'Which features do you want?',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (key, icon, label) in gymFeatureOptions)
                FilterChip(
                  avatar: Icon(icon, size: 16),
                  label: Text(label),
                  selected: _features.contains(key),
                  onSelected: (on) => setState(() => on ? _features.add(key) : _features.remove(key)),
                ),
            ],
          ),
        ),
        _actions(primary: 'Save and continue', onPrimary: _saveSetup, onBack: () => _toPlans()),
      ],
    );
  }

  Widget _sectionsStep() {
    final p = context.palette;
    const suggestions = [
      ('Morning batch', false),
      ('Evening batch', false),
      ('Women only', false),
      ('Senior citizens', false),
      ('Day scholar 18-21', false),
      ('Staff family', true),
    ];
    final have = {for (final s in _sections) s.label.toLowerCase()};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          'Member sections',
          'Group your members your way, then pick a section when you accept someone. Give a section its own monthly fee '
              '(e.g. day scholars ${Money.format(500)}, hostellers free) and it is billed automatically on approval. Tap a section to set its fee.',
        ),
        _card(
          icon: LucideIcons.layoutGrid,
          title: 'Your sections',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _sections)
                InputChip(
                  label: Text(s.feeExempt
                      ? '${s.label} (no fee)'
                      : s.feeAmount != null
                          ? '${s.label} · ${Money.format(s.feeAmount!)} a month'
                          : s.label),
                  tooltip: s.feeExempt ? null : 'Set monthly fee',
                  onPressed: s.feeExempt || _busy ? null : () => _setSectionFee(s),
                  // Built-in sections stay; the ones you add can be archived.
                  onDeleted: s.builtin || _busy ? null : () => _removeSection(s),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _card(
          icon: LucideIcons.plus,
          title: 'Add a section',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RepsiTextField(
                label: 'Section name',
                hintText: 'e.g. Day scholar 18-21',
                controller: _sectionName,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Members here pay no fee', style: AppTypography.body.copyWith(color: p.text)),
                    Text('No dues, invoices or reminders for this section.',
                        style: AppTypography.caption.copyWith(color: p.textMuted)),
                  ]),
                ),
                Switch(value: _sectionFree, onChanged: (v) => setState(() => _sectionFree = v)),
              ]),
              if (!_sectionFree) ...[
                const SizedBox(height: 8),
                RepsiTextField(
                  label: 'Monthly fee (${Money.unit}, optional)',
                  hintText: 'Empty = plan price',
                  controller: _sectionFee,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
              ],
              const SizedBox(height: 8),
              RepsiButton(
                text: 'Add section',
                variant: RepsiButtonVariant.outline,
                leadingIcon: Icon(LucideIcons.plus, size: 16, color: p.text),
                onPressed: _busy ? null : _addSection,
              ),
              const SizedBox(height: 14),
              Text('Quick add', style: AppTypography.caption.copyWith(color: p.textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (label, free) in suggestions)
                    if (!have.contains(label.toLowerCase()))
                      ActionChip(
                        avatar: const Icon(LucideIcons.plus, size: 14),
                        label: Text(label),
                        onPressed: _busy ? null : () => _addSection(label, free),
                      ),
                ],
              ),
            ],
          ),
        ),
        _actions(
          primary: 'Continue',
          onPrimary: () => _toPayments(),
          onBack: () => _go(_Step.team),
          secondary: 'Skip for now',
          onSecondary: () => _toPayments(),
        ),
      ],
    );
  }

  Widget _paymentsStep() {
    final p = context.palette;
    String? upi(String? v) {
      final s = v?.trim() ?? '';
      return s.isEmpty || RegExp(r'^[\w.\-]{2,}@[A-Za-z][A-Za-z0-9.]{1,}$').hasMatch(s)
          ? null
          : 'Enter a valid UPI ID, e.g. yourgym@okaxis.';
    }

    String? mobile(String? v) {
      final s = v?.trim() ?? '';
      return s.isEmpty || RegExp(r'^[6-9]\d{9}$').hasMatch(s) ? null : 'Enter a valid 10-digit number.';
    }

    String? ifsc(String? v) {
      final s = v?.trim().toUpperCase() ?? '';
      if (_bankAccount.text.trim().isEmpty || !_inIndia) return null;
      return RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(s) ? null : 'Enter a valid IFSC, e.g. SBIN0001234.';
    }

    String? account(String? v) {
      final s = v?.trim() ?? '';
      if (!_inIndia) return s.isEmpty || s.length >= 5 ? null : 'Check the account number.';
      return s.isEmpty || RegExp(r'^\d{9,18}$').hasMatch(s) ? null : 'Account numbers have 9 to 18 digits.';
    }

    Widget pair(Widget a, Widget b) => context.isTabletUp
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)])
        : Column(children: [a, const SizedBox(height: 12), b]);

    return Form(
      key: _payForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('How members pay you', 'Shown to members when they pay dues. Add any you use; at least one is needed.'),
          if (_inIndia) ...[
          _card(
            icon: LucideIcons.smartphone,
            title: 'UPI',
            child: Column(children: [
              pair(
                RepsiTextField(label: 'UPI ID', hintText: 'yourgym@okaxis', controller: _upiId, validator: upi),
                RepsiTextField(
                  label: 'UPI mobile number',
                  hintText: '98765 43210',
                  controller: _upiPhone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                  validator: mobile,
                ),
              ),
              const SizedBox(height: 12),
              RepsiTextField(label: 'Name on UPI', hintText: 'As shown when members pay', controller: _upiName),
            ]),
          ),
          const SizedBox(height: 14),
          ],
          _card(
            icon: LucideIcons.qrCode,
            title: 'Payment QR code',
            done: _qrName != null,
            child: Row(children: [
              Container(
                width: 72,
                height: 72,
                clipBehavior: Clip.antiAlias,
                decoration:
                    BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: Border.all(color: p.border)),
                child: _qrPreview != null
                    ? Image.memory(Uint8List.fromList(_qrPreview!), fit: BoxFit.cover)
                    : Icon(LucideIcons.qrCode, color: p.textMuted),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  RepsiButton(
                    text: _qrName == null ? 'Upload QR' : 'Replace QR',
                    variant: RepsiButtonVariant.outline,
                    leadingIcon: Icon(LucideIcons.upload, size: 16, color: p.text),
                    onPressed: _busy ? null : _pickQr,
                  ),
                  const SizedBox(height: 6),
                  Text(_qrName ?? (_inIndia ? 'Screenshot of your GPay, PhonePe or Paytm QR.' : 'A picture of the QR code from your payment app.'),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          _card(
            icon: LucideIcons.landmark,
            title: 'Bank account',
            child: Column(children: [
              pair(
                RepsiTextField(label: 'Account holder', controller: _bankHolder, textCapitalization: TextCapitalization.words),
                RepsiTextField(label: 'Bank name', controller: _bankName, textCapitalization: TextCapitalization.words),
              ),
              const SizedBox(height: 12),
              pair(
                RepsiTextField(
                  label: _inIndia ? 'Account number' : 'Account number or IBAN',
                  controller: _bankAccount,
                  keyboardType: _inIndia ? TextInputType.number : TextInputType.text,
                  inputFormatters: _inIndia
                      ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(18)]
                      : [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 \-]')), LengthLimitingTextInputFormatter(42)],
                  validator: account,
                ),
                RepsiTextField(
                  label: _inIndia ? 'IFSC' : 'SWIFT, sort code or routing number',
                  hintText: _inIndia ? 'SBIN0001234' : null,
                  controller: _bankIfsc,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [LengthLimitingTextInputFormatter(_inIndia ? 11 : 20)],
                  validator: ifsc,
                ),
              ),
            ]),
          ),
          _actions(primary: 'Save and continue', onPrimary: _savePayments, onBack: _toSections),
        ],
      ),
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
        _heading(
            'Ready to open', 'Your free trial starts now. Next on your dashboard: add your first members or share your join code.'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusLg), border: p.cardBorder),
          child: Column(children: [
            line(LucideIcons.building2, 'Business', '${profile['name'] ?? _name.text}'),
            Divider(height: 1, color: p.border),
            line(LucideIcons.mapPin, 'Address', address.isEmpty ? '—' : address),
            Divider(height: 1, color: p.border),
            line(LucideIcons.clock, 'Mon – Sat', '${_weekOpen.format(context)} – ${_weekClose.format(context)}'),
            Divider(height: 1, color: p.border),
            line(LucideIcons.globe, 'Region', '$_timezone · $_currency'),
            Divider(height: 1, color: p.border),
            line(LucideIcons.idCard, 'Plans', _plans.isEmpty ? '—' : _plans.map((e) => e['name']).join(', ')),
            Divider(height: 1, color: p.border),
            line(LucideIcons.userCheck, 'Trainers', _trainers == 0 ? 'None' : '$_trainers'),
            Divider(height: 1, color: p.border),
            line(LucideIcons.layoutGrid, 'Features', '${_features.length} selected'),
          ]),
        ),
        _actions(primary: 'Open my dashboard', onPrimary: _launch, onBack: () => _go(_Step.brand)),
      ],
    );
  }
}

class _VerifiedChip extends StatelessWidget {
  const _VerifiedChip();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: p.successSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(LucideIcons.badgeCheck, size: 14, color: p.success),
        const SizedBox(width: 4),
        Text('Verified', style: AppTypography.caption.copyWith(color: p.success, fontWeight: FontWeight.w700)),
      ]),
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
      builder: (context, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child)),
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
          const SizedBox(height: 36),
          Text('GYM SETUP',
              style: AppTypography.caption.copyWith(color: AppColors.primaryBright, letterSpacing: 1, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            gymName?.isNotEmpty == true ? gymName! : 'Your business',
            style: AppTypography.heading.copyWith(color: AppColors.inkText, fontSize: 22),
          ),
          const SizedBox(height: 24),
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
                ? const Icon(Icons.check_rounded, size: 16, color: AppColors.onPrimary)
                : Text('${index + 1}',
                    style: AppTypography.caption
                        .copyWith(color: active ? AppColors.primaryBright : AppColors.inkTextSecondary, fontWeight: FontWeight.w700)),
          ),
          if (!last) Container(width: 1.5, height: 18, color: state == 1 ? AppColors.primary : AppColors.inkBorder),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body.copyWith(
                color: state == 0 ? AppColors.inkText : AppColors.inkTextSecondary,
                fontWeight: state == 0 ? FontWeight.w700 : FontWeight.w500,
              ),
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
