import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/routes/route_names.dart';
import 'package:mobile/shared/models/user_model.dart';

void main() {
  test('front-desk staff open the business home, trainers their own', () {
    expect(RouteNames.roleDashboard('STAFF'), RouteNames.ownerDashboard);
    expect(RouteNames.roleDashboard('TRAINER'), RouteNames.trainerDashboard);
    expect(RouteNames.roleDashboard('OWNER'), RouteNames.ownerDashboard);
  });

  test('only the STAFF role counts as front desk', () {
    UserModel user(String role) => UserModel.fromJson({'id': 'u', 'name': 'A', 'email': 'a@b.c', 'role': role});
    expect(user('STAFF').isFrontDesk, isTrue);
    for (final role in ['OWNER', 'MANAGER', 'TRAINER', 'MEMBER']) {
      expect(user(role).isFrontDesk, isFalse, reason: role);
    }
  });
}
