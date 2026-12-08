import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/config/app_config.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/core/web/classic_web.dart';
import 'package:mobile/features/gym_admin/data/gym_admin_repository.dart';
import 'package:mobile/features/gym_admin/views/gym_join_view.dart';
import 'package:mobile/features/gym_admin/views/membership_plans_view.dart';
import 'package:mobile/features/gym_admin/views/payment_approvals_view.dart';
import 'package:mobile/features/owner_tools/trainers/owner_trainers_api.dart';

class _FakeRepo extends GymAdminRepository {
  _FakeRepo() : super(ApiClient(storage: SecureStorageService()));
  final calls = <String>[];

  @override
  Future<void> approve(String id) async => calls.add('approve:$id');

  @override
  Future<void> reject(String id, String reason) async => calls.add('reject:$id:$reason');

  @override
  Future<List<int>> receipt(String id) async => const [];

  @override
  Future<GymPlan> createPlan(Map<String, dynamic> body) async {
    calls.add('create:${body['name']}:${body['duration_months']}:${body['price']}');
    return GymPlan(id: 'new', name: body['name'] as String, durationMonths: body['duration_months'] as int, price: body['price'] as double, isActive: true);
  }

  @override
  Future<void> approveJoin(String id, {Map<String, dynamic>? setup}) async =>
      calls.add('approveJoin:$id:${setup?['plan_id'] ?? '-'}:${setup?['end_date'] ?? '-'}:${setup?['amount_due'] ?? '-'}');

  @override
  Future<void> declineJoin(String id) async => calls.add('declineJoin:$id');

  @override
  Future<String> removePlan(String id) async {
    calls.add('remove:$id');
    return 'Plan has membership history; deactivated successfully';
  }
}

const _sub = PaymentSubmission(
  id: 's1',
  memberId: 'm1',
  memberName: 'Priya Sharma with a fairly long name',
  memberPhone: '+91 98765 43210',
  invoiceNumber: 'INV-0042',
  invoiceTotal: 1500,
  planName: 'Quarterly',
  amount: 1500,
  currency: 'INR',
  method: 'upi',
  transactionRef: 'UTR123456789',
  status: 'pending_review',
);

final _plans = [
  const GymPlan(id: 'p1', name: 'Monthly', durationMonths: 1, price: 1200, isActive: true, description: 'Gym floor'),
  const GymPlan(id: 'p2', name: 'Annual', durationMonths: 12, price: 9999, isActive: true),
  const GymPlan(id: 'p3', name: 'Old festival offer', durationMonths: 3, price: 2000, isActive: false),
];

Future<_FakeRepo> _pump(WidgetTester tester, Widget screen, Size size, {bool dark = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = _FakeRepo();
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      gymAdminRepositoryProvider.overrideWithValue(repo),
      paymentSubmissionsProvider.overrideWith((ref, q) async => q.status == 'approved' ? const [] : const [_sub]),
      gymPlansProvider.overrideWith((ref) async => _plans),
      ownerTrainersProvider.overrideWith((ref) async => const []),
      activeGymCodeProvider.overrideWithValue('nitheesh-gym'),
      joinRequestsProvider.overrideWith((ref) async => const [
            JoinRequest(id: 'j1', name: 'Muthu Kumar', phone: '+919876500001', message: 'I train here in the mornings'),
          ]),
    ],
    child: MaterialApp(theme: dark ? AppTheme.dark() : AppTheme.light(), home: screen),
  ));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  test('classic web links go through the web login with a same-site redirect', () {
    final u = ClassicWeb.pageUri('praveen', '/payments/finance');
    expect(u.toString(), 'https://repsi.app/login?redirect=%2Fpraveen%2Fpayments%2Ffinance');
    expect(ClassicWeb.pageUri(null, 'crm').queryParameters['redirect'], '/crm');
  });

  test('control center link signs the admin in once with a code in the fragment', () {
    final u = ClassicWeb.adminUri('/gyms/abc', handoffCode: 'CODE123');
    expect(u.host, 'www.repsi.app');
    expect(u.path, '/login');
    expect(u.queryParameters['redirect'], '/superadmin/gyms/abc');
    expect(u.fragment, 'handoff=CODE123'); // never sent to a server in the request line
    expect(ClassicWeb.adminUri('overview').fragment, isEmpty);
    expect(ClassicWeb.adminUri('overview').queryParameters['redirect'], '/superadmin/overview');
  });

  test('only loopback addresses may use http in release builds', () {
    expect(AppConfig.isLoopbackHttp('http://127.0.0.1:8000/api/v1'), isTrue);
    expect(AppConfig.isLoopbackHttp('http://localhost:8000/api/v1'), isTrue);
    expect(AppConfig.isLoopbackHttp('http://api.repsi.app/api/v1'), isFalse);
    expect(AppConfig.isLoopbackHttp('http://127.0.0.1.evil.com/api'), isFalse);
  });

  test('join link carries the gym code as its last path segment', () {
    expect(gymJoinLink('nitheesh-gym'), 'https://my.repsi.app/join/nitheesh-gym');
  });

  for (final size in const [Size(360, 740), Size(1280, 800)]) {
    final tag = '${size.width.toInt()}px';

    testWidgets('gym code screen shows the code and approves a join request ($tag)', (tester) async {
      final repo = await _pump(tester, const GymJoinView(), Size(size.width, 1800));
      expect(tester.takeException(), isNull);
      expect(find.text('nitheesh-gym'), findsOneWidget);
      expect(find.text('Muthu Kumar'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
      await tester.pumpAndSettle();
      // The set-up sheet: "Approve only" approves without a plan.
      expect(find.text('Approve Muthu Kumar'), findsOneWidget);
      await tester.tap(find.text('Approve only'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['approveJoin:j1:-:-:-']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('approving with a plan sends the due date and dues ($tag)', (tester) async {
      final repo = await _pump(tester, const GymJoinView(), Size(size.width, 1800));
      await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No plan yet'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Monthly').last);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '1200'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Approve').last);
      await tester.pumpAndSettle();
      expect(repo.calls.single, startsWith('approveJoin:j1:p1:'));
      expect(repo.calls.single, endsWith(':1200.0'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('payment approvals: list, review and approve ($tag)', (tester) async {
      final repo = await _pump(tester, const PaymentApprovalsView(), size);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Priya Sharma'), findsOneWidget);
      await tester.tap(find.textContaining('Priya Sharma'));
      await tester.pumpAndSettle();
      expect(find.text('UTR123456789'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Approve').last);
      await tester.pumpAndSettle();
      expect(repo.calls, ['approve:s1']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('payment approvals: reject needs a reason ($tag)', (tester) async {
      final repo = await _pump(tester, const PaymentApprovalsView(), size, dark: true);
      await tester.tap(find.textContaining('Priya Sharma'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Reject'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Reject')); // empty reason: nothing happens
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Reject'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Not received');
      await tester.tap(find.widgetWithText(FilledButton, 'Reject'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['reject:s1:Not received']);
    });

    testWidgets('membership plans: active only by default, create and remove ($tag)', (tester) async {
      final repo = await _pump(tester, const MembershipPlansView(), size);
      expect(tester.takeException(), isNull);
      expect(find.text('Monthly'), findsOneWidget);
      expect(find.text('Old festival offer'), findsNothing);
      await tester.tap(find.text('Show inactive plans'));
      await tester.pumpAndSettle();
      expect(find.text('Old festival offer'), findsOneWidget);

      await tester.tap(find.text('New plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.text('Give the plan a name'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Half-yearly');
      await tester.enterText(find.widgetWithText(TextFormField, 'Price'), '5500');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['create:Half-yearly:1:5500.0']);

      await tester.tap(find.byTooltip('Plan actions').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(repo.calls.last, startsWith('remove:'));
      expect(tester.takeException(), isNull);
    });
  }
}
