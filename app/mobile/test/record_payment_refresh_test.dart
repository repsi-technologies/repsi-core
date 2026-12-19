import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/providers/api_provider.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/dashboard/providers/dashboard_provider.dart';
import 'package:mobile/features/members/providers/member_detail_provider.dart';
import 'package:mobile/features/members/providers/member_provider.dart';
import 'package:mobile/features/owner_tools/finance_tools/owner_finance_tools_api.dart';

/// Answers like the server: the member owes 4000 until a payment is posted.
class _FakeApi extends ApiClient {
  _FakeApi() : super(storage: SecureStorageService());
  bool paid = false;

  Map<String, dynamic> get _member => {
        'id': 'm1',
        'first_name': 'Satish',
        'last_name': 'Rajan',
        'status': 'ACTIVE',
        'payment': {'status': paid ? 'paid' : 'due', 'amount_due': paid ? 0 : 4000},
      };

  Response<T> _ok<T>(String path, Object? data) =>
      Response<T>(requestOptions: RequestOptions(path: path), statusCode: 200, data: data as T);

  @override
  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, Options? options}) async {
    if (path.endsWith('/m1')) return _ok(path, _member);
    if (path.contains('dues/outstanding')) return _ok<T>(path, {'items': <dynamic>[], 'total': paid ? 0 : 4000, 'by_age': <String, dynamic>{}});
    if (path.contains('members')) return _ok(path, [_member]);
    if (path.contains('payments')) return _ok(path, <dynamic>[]);
    return _ok(path, <String, dynamic>{});
  }

  @override
  Future<Response<T>> post<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options}) async {
    paid = true;
    return _ok(path, <String, dynamic>{});
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('recording a payment refreshes the label on the profile and in the list', () async {
    final c = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(_FakeApi())]);
    addTearDown(c.dispose);
    final profile = c.listen(memberDetailProvider('m1'), (_, __) {});
    final list = c.listen(memberListProvider, (_, __) {});
    c.listen(dashboardProvider, (_, __) {});
    c.listen(ownerDuesProvider, (_, __) {});
    expect((await c.read(ownerDuesProvider.future)).total, 4000);
    expect((await c.read(memberDetailProvider('m1').future)).payment?.status, 'due');

    await c.read(memberActionsProvider).recordPayment('m1', 4000, 'cash');
    await c.read(memberDetailProvider('m1').future);
    await pumpEventQueue();

    expect(profile.read().value?.payment?.status, 'paid');
    expect((await c.read(ownerDuesProvider.future)).total, 0);
    expect(list.read().members.single.payment?.status, 'paid');
  });
}
