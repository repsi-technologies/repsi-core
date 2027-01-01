import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/activity/views/activity_detail_view.dart';
import 'package:mobile/features/activity/views/share_cards_view.dart';
import 'package:mobile/core/providers/storage_provider.dart';
import 'package:mobile/features/health/data/health_data_source.dart';
import 'package:mobile/features/health/data/health_models.dart';
import 'package:mobile/features/health/data/health_repository.dart';
import 'package:mobile/features/health/providers/health_provider.dart';
import 'package:mobile/features/member/presentation/views/member_activity_view.dart';
import 'package:mobile/features/personal/providers/personal_provider.dart';
import 'package:mobile/features/personal/views/health_steps_view.dart';
import 'package:mobile/features/personal/views/partner_shop_view.dart';

import 'support/fake_personal.dart';

const _walk = {
  'id': 'w1', 'title': 'Evening walk', 'activity_type': 'walking', 'performed_on': '2026-12-31', 'started_at': '2026-12-31T12:30:00Z',
  'distance_meters': 3200, 'duration_seconds': 2400, 'moving_seconds': 2400,
};
const _lift = {
  'id': 'g1', 'title': 'Chest day', 'activity_type': 'strength', 'performed_on': '2026-12-30', 'started_at': '2026-12-30T12:30:00Z',
  'duration_seconds': 3000, 'total_volume_kg': 4200, 'calories_kcal': 310,
};
const _waiting = {'title': 'Offline run', 'activity_type': 'running', 'distance_meters': 1000, 'duration_seconds': 400};

class _Repo extends FakePersonalRepo {
  @override
  Future<List<Map<String, dynamic>>> fetchActivities({int days = 90, String? activityType}) async => [_walk, _lift, _waiting];
}

class _Health extends HealthRepository {
  _Health(this.steps) : super(ApiClient(storage: SecureStorageService()));
  final int steps;
  @override
  Future<HealthSummary> summary({int days = 7}) async => HealthSummary(
        days: [DailyActivity(day: DateTime.now(), steps: steps, distanceMeters: steps * 0.7)],
        todaySteps: steps,
        averageSteps: steps,
      );
}

class _NoPhoneSteps implements HealthDataSource {
  @override
  Future<HealthAvailability> availability() async => HealthAvailability.unsupported;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

List<Override> _steps(int steps) => [
      secureStorageServiceProvider.overrideWithValue(SecureStorageService()),
      healthDataSourceProvider.overrideWithValue(_NoPhoneSteps()),
      healthRepositoryProvider.overrideWithValue(_Health(steps)),
    ];

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('past activities on the Progress screen open, and from there can be shared', (tester) async {
    await pumpPersonal(tester, const MemberActivityView(), _Repo(), size: const Size(390, 2200), overrides: [
      ..._steps(0),
      personalProgressProvider.overrideWith((ref, days) async => <String, dynamic>{}),
    ]);
    await tester.pump(const Duration(seconds: 1));
    await snap(tester, 'progress');
    expect(tester.takeException(), isNull);

    // Still on the phone only: nothing to open yet.
    await tester.tap(find.text('Offline run'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ActivityDetailView), findsNothing);

    await tester.tap(find.text('Evening walk'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ActivityDetailView), findsOneWidget);
    await tester.tap(find.text('Share or save a picture'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('3.20 km'), findsWidgets);
    expect(find.text('Save to phone'), findsOneWidget);
  });

  testWidgets('a workout without a distance can be shared too', (tester) async {
    await pumpPersonal(tester, const ActivityDetailView(activity: _lift), _Repo(), size: const Size(360, 740));
    await tester.tap(find.text('Share or save a picture'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('50:00'), findsOneWidget);
    expect(find.text('4200 kg'), findsOneWidget);
    expect(find.text('0.00 km'), findsNothing);
    await snap(tester, 'share-workout-sticker');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Story'));
    await tester.pumpAndSettle();
    await snap(tester, 'share-workout-story');
    expect(tester.takeException(), isNull);
  });

  for (final (size, dark) in const [(Size(390, 1400), false), (Size(320, 1400), true)]) {
    testWidgets("today's steps can be shared (${size.width.toInt()})", (tester) async {
      await pumpPersonal(tester, const HealthStepsView(), _Repo(), size: size, dark: dark, overrides: [
        ..._steps(8432),
      ]);
      await tester.pump(const Duration(seconds: 1));
      await snap(tester, 'steps-${size.width.toInt()}${dark ? '-dark' : ''}');
      await tester.tap(find.text('Share my steps'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('5.90 km'), findsWidgets);
      await snap(tester, 'share-steps-${size.width.toInt()}');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('no steps yet: nothing to share', (tester) async {
    await pumpPersonal(tester, const HealthStepsView(), _Repo(), size: const Size(390, 1400), overrides: [
      ..._steps(0),
    ]);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Share my steps'), findsNothing);
  });

  testWidgets('where pictures cannot be shared, it is downloaded and the screen says so', (tester) async {
    final saved = <String>[];
    await pumpPersonal(tester, ShareCardsView(cards: statCards(title: 'Steps today', date: 'Thu, 31 Dec 2026', stats: const [('Steps', '8,432')])), _Repo(), overrides: [
      imageSharerProvider.overrideWithValue((png, name, _) async => false),
      imageSaverProvider.overrideWithValue((Uint8List png, name) async {
        saved.add(name);
        return true;
      }),
    ]);
    await tester.runAsync(() async {
      await tester.tap(find.text('Share picture'));
      for (var i = 0; i < 60 && find.textContaining('it was downloaded').evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    expect(find.textContaining('it was downloaded'), findsOneWidget);
    expect(saved, ['repsi-sticker.png']);
  });

  group('shop', () {
    Map<String, dynamic> product(int n) => {'id': 'p$n', 'title': 'Whey $n', 'partner_name': 'Nutrabay', 'merchant': 'nutrabay', 'price_label': '₹1,999'};

    testWidgets('shows more than the first 40 products, and only categories that have any', (tester) async {
      final asked = <String?>[];
      await pumpPersonal(tester, const PartnerShopView(), _Repo(), size: const Size(390, 12000), overrides: [
        shopRecommendedProvider.overrideWith((ref) async => []),
        shopFiltersProvider.overrideWith((ref) async => (categories: {'protein', 'creatine'}, merchants: {'nutrabay'})),
        shopOffersProvider.overrideWith((ref, key) async {
          asked.add(key);
          if (key!.startsWith('protein')) return [product(1)];
          return key.endsWith('|2') ? [for (var i = 41; i <= 45; i++) product(i)] : [for (var i = 1; i <= 40; i++) product(i)];
        }),
      ]);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Creatine'), findsOneWidget);
      expect(find.text('Smartwatches'), findsNothing);
      expect(find.text('Amazon'), findsNothing);
      expect(find.text('Whey 40'), findsOneWidget);
      expect(find.text('Whey 45'), findsNothing);
      await tester.tap(find.text('Show more'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Whey 1'), findsOneWidget);
      expect(find.text('Whey 45'), findsOneWidget);
      expect(find.text('Show more'), findsNothing);
      // Choosing a category starts again from its first page.
      await tester.tap(find.text('Protein'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(asked.last, 'protein|||');
      expect(find.text('Whey 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
