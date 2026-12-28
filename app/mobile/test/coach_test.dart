import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/routes/route_names.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/localization/app_locale.dart';
import 'package:mobile/features/coach/coach_api.dart';
import 'package:mobile/features/coach/coach_widgets.dart';
import 'package:mobile/features/coach/views/my_sessions_view.dart';
import 'package:mobile/features/personal/views/mode_toggle.dart';
import 'package:mobile/features/tools_off/tools_off.dart';
import 'package:mobile/l10n/l10n.dart';
import 'package:mobile/shared/models/user_model.dart';

CoachSession _session(Duration untilStart, {String? link, String status = 'SCHEDULED'}) => CoachSession(
    id: 's${untilStart.inMinutes}', title: 'Strength', startsAt: DateTime.now().add(untilStart), minutes: 60,
    meetingLink: link, status: status, memberName: 'Priya Nair', trainerName: 'Nisha Menon');

Widget _app(Widget home, {List<Override> overrides = const [], Locale locale = const Locale('en'), bool dark = false}) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      ),
    );

void main() {
  test('the call opens 15 minutes before an online session and closes when it ends', () {
    final now = DateTime(2026, 12, 25, 10);
    CoachSession at(DateTime t, {String? link = 'https://meet.example/a', String status = 'SCHEDULED'}) =>
        CoachSession(id: '1', title: 'x', startsAt: t, minutes: 60, meetingLink: link, status: status);
    expect(at(now.add(const Duration(minutes: 16))).canJoin(now), isFalse);
    expect(at(now.add(const Duration(minutes: 15))).canJoin(now), isTrue);
    expect(at(now.subtract(const Duration(minutes: 59))).canJoin(now), isTrue);
    expect(at(now.subtract(const Duration(minutes: 60))).canJoin(now), isFalse);
    expect(at(now, link: null).canJoin(now), isFalse); // in person
    expect(at(now, status: 'CANCELLED').canJoin(now), isFalse);
  });

  test('only the owner of a coaching space is a solo trainer; tools that are off survive a restart', () {
    UserModel user(String role, String kind) => UserModel.fromJson({
          'id': 'u', 'email': 'a@example.com', 'full_name': 'A', 'role': role, 'workspace_id': 'w', 'workspace_kind': kind,
          'tools_off': [{'key': 'team', 'label': 'Staff accounts', 'why': 'gym_only'}],
        });
    expect(user('OWNER', 'coaching').isCoach, isTrue);
    expect(user('OWNER', 'gym').isCoach, isFalse);
    expect(user('USER', 'coaching').isCoach, isFalse);
    expect(user('USER', 'coaching').inCoachingSpace, isTrue);
    final again = UserModel.fromJson(user('OWNER', 'coaching').toJson());
    expect(again.isCoach, isTrue);
    expect(again.toolsOff.single['key'], 'team');
  });

  test('each of the four sign-up choices keeps its journey', () {
    for (final j in ['gym_owner', 'trainer', 'member', 'independent']) {
      expect(RouteNames.signupJourney(Uri.parse(RouteNames.signupAs(j)).queryParameters['as']), j);
    }
  });

  test('Personal is only a choice for people who also run or work somewhere', () {
    expect(worksSomewhere([{'role': 'USER'}, {'role': 'member'}]), isFalse);
    expect(worksSomewhere([{'role': 'USER'}, {'role': 'OWNER'}]), isTrue);
    expect(worksSomewhere([{'role': 'TRAINER'}]), isTrue);
  });

  for (final lang in AppLanguage.values) {
    for (final dark in [false, true]) {
      testWidgets('my sessions fits a small phone in ${lang.name}, ${dark ? 'dark' : 'light'}', (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(_app(const MySessionsView(), dark: dark, locale: Locale(lang.code), overrides: [
          coachSessionsProvider.overrideWith((ref) async => [
                _session(const Duration(minutes: 10), link: 'https://meet.example/a'),
                _session(const Duration(hours: 5), link: 'https://meet.example/a'),
                _session(const Duration(hours: 30)),
              ]),
        ]));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(CoachSessionCard), findsWidgets);
      });
    }
  }

  testWidgets('a tool Repsi turned off says why and how to get in touch', (tester) async {
    await tester.pumpWidget(_app(const ToolOffView(
        tool: {'key': 'crm', 'label': 'CRM and leads', 'why': 'blocked', 'reason': 'Unpaid invoice'})));
    expect(find.text('Turned off by Repsi'), findsOneWidget);
    expect(find.textContaining('Unpaid invoice'), findsOneWidget);
    expect(find.textContaining('contact@repsi.app'), findsOneWidget);
  });
}
