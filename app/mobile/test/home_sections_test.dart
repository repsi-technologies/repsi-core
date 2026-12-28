import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/features/dashboard/views/home_sections.dart';
import 'package:mobile/features/owner_tools/finance_tools/owner_finance_tools_api.dart';
import 'package:mobile/l10n/app_localizations.dart';
import 'package:mobile/shared/models/dashboard_metrics_model.dart';
import 'package:mobile/shared/money.dart';

final _metrics = DashboardMetricsModel(
  activeMembers: 40,
  monthlyRevenue: 5210,
  todayAttendance: 9,
  expiringMemberships: 1,
  insideNow: 4,
  checkinsByHour: const [
    ChartDataPointModel(label: '6', value: 3),
    ChartDataPointModel(label: '7', value: 6),
  ],
  plansEnding: [PlanEnding(memberId: 'm1', name: 'Asha Pillai', planName: 'Monthly', endDate: DateTime(2030, 1, 4))],
);

const _dues = DuesSummary(total: 90, byAge: {}, items: [
  DueRow(invoiceId: 'i1', invoiceNumber: '1', memberId: 'm2', memberName: 'Hari Raman', total: 90, paid: 0, balance: 90, daysOverdue: 3),
]);

void main() {
  tearDown(() => Money.use('INR'));

  // 320 is the smallest phone; 1100 is the four-in-a-row layout on a computer.
  for (final width in [320.0, 700.0, 1100.0]) {
    for (final lang in ['en', 'ta', 'ml', 'hi']) {
      testWidgets('home blocks show names and amounts at ${width.toInt()}px in $lang', (tester) async {
        Money.use('USD');
        tester.view
          ..physicalSize = Size(width, 2600)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ProviderScope(
          overrides: [ownerDuesProvider.overrideWith((ref) async => _dues)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: Locale(lang),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(children: [
                  HomeStats(metrics: _metrics),
                  const PaymentsDueCard(),
                  PlansEndingCard(metrics: _metrics),
                  CheckinsByHourCard(metrics: _metrics),
                ]),
              ),
            ),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
        for (final name in ['Hari Raman', 'Asha Pillai']) {
          expect(tester.getSize(find.text(name)).width, greaterThan(60), reason: '$name is on screen');
        }
        expect(find.textContaining(r'$5,210'), findsOneWidget);
        expect(find.textContaining(r'$90'), findsWidgets);
      });
    }
  }
}
