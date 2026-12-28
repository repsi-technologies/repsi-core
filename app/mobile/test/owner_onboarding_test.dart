import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/auth/services/auth_service.dart';
import 'package:mobile/features/gym_admin/data/member_sections.dart';
import 'package:mobile/features/gym_owner/onboarding/owner_onboarding_api.dart';
import 'package:mobile/features/gym_owner/onboarding/owner_onboarding_view.dart';
import 'package:mobile/l10n/l10n.dart';
import 'package:mobile/shared/models/user_model.dart';
import 'package:mobile/shared/widgets/repsi_text_field.dart';

class _SignedIn extends AuthNotifier {
  _SignedIn(SecureStorageService storage)
      : super(authService: AuthService(apiClient: ApiClient(storage: storage)), storage: storage) {
    state = AuthState(
      status: AuthStatus.authenticated,
      token: 't',
      user: UserModel(id: 'u1', email: 'owner@example.com', fullName: 'Ravi Kumar', isSuperadmin: false, isActive: true),
    );
  }

  @override
  Future<void> initSession() async {}
}

/// In-memory server: records what the onboarding screen sends.
class _FakeApi implements OwnerOnboardingApi {
  bool hasWorkspace;
  bool phoneVerified;
  bool emailVerified;
  bool business;
  bool preferences;
  int? trainers;
  List<String> features = const [];
  final plansList = <Map<String, dynamic>>[];
  final calls = <String>[];
  String? linkedPhone;

  _FakeApi({
    this.hasWorkspace = false,
    this.phoneVerified = false,
    this.emailVerified = false,
    this.business = false,
    this.preferences = false,
  });

  OwnerOnboardingState get _now => OwnerOnboardingState(
        hasWorkspace: hasWorkspace,
        workspaceSlug: hasWorkspace ? 'apex' : null,
        completed: false,
        steps: {'business': business, 'preferences': preferences},
        profile: hasWorkspace
            ? {'name': 'Apex Fitness', 'phone': '+919845012345', 'managed_features': features, 'trainers_needed': trainers}
            : const {},
        user: {
          'email': 'owner@example.com',
          'phone': linkedPhone ?? (phoneVerified ? '+919845012345' : null),
          'phone_verified': phoneVerified,
          'email_verified': emailVerified,
        },
      );

  @override
  Future<OwnerOnboardingState> state() async => _now;

  @override
  Future<void> requestPhoneOtp(String phone, String country) async => calls.add('otp:$phone');

  @override
  Future<void> verifyPhone(String phone, String code, String country) async {
    calls.add('verify:$phone:$code');
    phoneVerified = true;
    linkedPhone = '+91$phone';
  }

  @override
  Future<void> requestEmailOtp() async => calls.add('email-otp');

  @override
  Future<void> verifyEmail(String code) async {
    calls.add('email:$code');
    emailVerified = true;
  }

  @override
  Future<List<Map<String, dynamic>>> plans() async => List.of(plansList);

  @override
  Future<void> createPlan(String name, int months, double price) async {
    plansList.add({'id': 'p${plansList.length}', 'name': name, 'duration_months': months, 'price': price, 'is_active': true});
  }

  @override
  Future<void> archivePlan(String id) async => plansList.removeWhere((p) => p['id'] == id);

  @override
  Future<OwnerOnboardingState> saveSetup(List<String> f, int t) async {
    features = f;
    trainers = t;
    calls.add('setup:${f.join(',')}:$t');
    return _now;
  }

  @override
  Future<String?> inviteTrainer(String repId) async {
    calls.add('invite:$repId');
    return 'Karthik';
  }

  @override
  Future<Map<String, dynamic>> paymentSettings() async => {};

  @override
  Future<void> savePaymentSettings(Map<String, dynamic> body) async => calls.add('pay:${body['upi_id']}');

  @override
  Future<void> uploadPaymentQr(List<int> bytes, String filename) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _FakeSections implements MemberSectionsApi {
  final created = <String>[];
  final fees = <String, double?>{};

  @override
  Future<List<MemberSection>> list({bool includeArchived = false}) async => [
        ...MemberSection.builtins,
        for (final l in created)
          MemberSection(key: l.toLowerCase().replaceAll(' ', '_'), label: l, feeAmount: fees[l]),
      ];

  @override
  Future<MemberSection> create(String label, {bool feeExempt = false, double? feeAmount}) async {
    created.add(label);
    fees[label] = feeAmount;
    return MemberSection(key: label.toLowerCase().replaceAll(' ', '_'), label: label, feeExempt: feeExempt, feeAmount: feeAmount);
  }

  @override
  Future<MemberSection> update(String key,
          {String? label, bool? feeExempt, bool? isActive, double? feeAmount, bool clearFee = false}) async =>
      MemberSection(key: key, label: label ?? key, feeAmount: feeAmount);
}

final _sections = _FakeSections();

Future<void> _show(WidgetTester tester, _FakeApi api) async {
  tester.view.physicalSize = const Size(1400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  FlutterSecureStorage.setMockInitialValues({});
  final storage = SecureStorageService();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authProvider.overrideWith((ref) => _SignedIn(storage)),
      ownerOnboardingApiProvider.overrideWithValue(api),
      memberSectionsApiProvider.overrideWithValue(_sections),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light(),
      home: const OwnerOnboardingView(),
    ),
  ));
  await _settle(tester);
}

Finder _field(String label) => find.descendant(
    of: find.ancestor(of: find.text(label).last, matching: find.byType(RepsiTextField)).first,
    matching: find.byType(TextFormField));

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('owner must verify mobile on WhatsApp and email before entering gym details', (tester) async {
    final api = _FakeApi();
    await _show(tester, api);

    await _tapText(tester, 'Start setup');
    expect(find.text('Verify your contact details'), findsOneWidget);

    await tester.enterText(_field('Your mobile number'), '9845012345');
    await _tapText(tester, 'Send WhatsApp code');
    expect(api.calls, contains('otp:9845012345'));

    await tester.enterText(_field('WhatsApp code'), '123456');
    await _tapText(tester, 'Verify');
    expect(api.calls, contains('verify:9845012345:123456'));

    // Email still unverified: cannot continue yet.
    await _tapText(tester, 'Continue');
    expect(find.text('Verify your contact details'), findsOneWidget);

    await _tapText(tester, 'Email me a code');
    await tester.enterText(_field('Email code'), '654321');
    await _tapText(tester, 'Verify');
    expect(api.calls, contains('email:654321'));
    expect(find.text('Verified'), findsNWidgets(2));

    await _tapText(tester, 'Continue');
    expect(find.text('Tell us about your business'), findsOneWidget);
    // The business phone is the verified number and can't be edited.
    expect(find.text('9845012345'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('plans, trainers and features, then payment details', (tester) async {
    final api = _FakeApi(hasWorkspace: true, phoneVerified: true, emailVerified: true, business: true, preferences: true);
    await _show(tester, api);
    expect(find.text('Your membership plans'), findsOneWidget);

    // Can't continue without a plan.
    await _tapText(tester, 'Continue');
    expect(find.text('Your membership plans'), findsOneWidget);

    await _tapText(tester, 'Quarterly');
    await tester.enterText(_field('Price (INR)'), '2700');
    await _tapText(tester, 'Add plan');
    expect(api.plansList.single['name'], 'Quarterly');
    expect(api.plansList.single['duration_months'], 3);

    await _tapText(tester, 'Continue');
    expect(find.text('Trainers & features'), findsWidgets);
    await _tapText(tester, '2');
    // Trainers can be invited by REPSI ID right here.
    await tester.enterText(_field('Trainer Repsi ID'), 'rep7k2m9q');
    await _tapText(tester, 'Invite');
    expect(api.calls, contains('invite:REP7K2M9Q'));
    expect(find.text('Karthik · invited'), findsOneWidget);
    await _tapText(tester, 'Shop');
    await _tapText(tester, 'Save and continue');
    expect(api.calls.where((c) => c.startsWith('setup:')).single, 'setup:members,memberships,payments,attendance,trainers,shop:2');

    // Owners define their own member sections before anyone joins.
    expect(find.text('Your sections'), findsOneWidget);
    expect(find.text('Day scholar'), findsOneWidget);
    await _tapText(tester, 'Morning batch');
    expect(_sections.created, ['Morning batch']);
    expect(find.text('Morning batch'), findsOneWidget);
    await tester.enterText(_field('Section name'), 'Day scholar 18-21');
    // A monthly fee for the section, billed instead of the plan price when someone joins it.
    await tester.enterText(_field('Monthly fee (₹, optional)'), '500');
    await _tapText(tester, 'Add section');
    expect(_sections.created, ['Morning batch', 'Day scholar 18-21']);
    expect(_sections.fees['Day scholar 18-21'], 500);
    expect(_sections.fees['Morning batch'], isNull);
    expect(find.text('Day scholar 18-21 · ₹500 a month'), findsOneWidget);
    await _tapText(tester, 'Continue');

    expect(find.text('How members pay you'), findsOneWidget);
    // Nothing entered: asks for at least one method.
    await _tapText(tester, 'Save and continue');
    expect(find.textContaining('at least one way'), findsOneWidget);

    await tester.enterText(_field('UPI ID'), 'not-a-upi');
    await _tapText(tester, 'Save and continue');
    expect(find.textContaining('valid UPI ID'), findsOneWidget);

    await tester.enterText(_field('UPI ID'), 'apex@okaxis');
    await _tapText(tester, 'Save and continue');
    expect(api.calls, contains('pay:apex@okaxis'));
    expect(find.text('Add your logo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
