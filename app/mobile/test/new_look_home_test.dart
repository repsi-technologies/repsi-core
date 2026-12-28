import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/features/member/presentation/widgets/home_dashboard.dart';
import 'package:mobile/features/public/landing/landing_view.dart';
import 'package:mobile/shared/widgets/live_dot.dart';
import 'package:mobile/shared/widgets/track_progress.dart';

Widget _host(Widget child, {bool still = false, double textScale = 1}) => MaterialApp(
      theme: AppTheme.light(),
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still, textScaler: TextScaler.linear(textScale)),
        child: c!,
      ),
      home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: child)),
    );

TodayActivityCard _card({int steps = 7240, int goal = 10000, VoidCallback? onStart, VoidCallback? onSteps}) =>
    TodayActivityCard(
      steps: steps,
      stepGoal: goal,
      streak: 3,
      activeMinutes: 31,
      calories: 342,
      waterMl: 1500,
      waterGoal: 2500,
      startLabel: 'Start Push day',
      onStart: onStart ?? () {},
      onSteps: onSteps ?? () {},
    );

void main() {
  testWidgets('the home card shows real steps and water as two lanes', (tester) async {
    await tester.pumpWidget(_host(_card()));
    await tester.pumpAndSettle();

    final lanes = tester.widget<TrackProgress>(find.byType(TrackProgress)).lanes;
    expect(lanes.map((l) => l.label), ['Steps', 'Water']);
    expect(lanes[0].value, closeTo(0.724, 0.001));
    expect(lanes[1].value, closeTo(0.6, 0.001));
    expect(find.text('7,240'), findsOneWidget);
    expect(find.text('of 10,000 steps'), findsOneWidget);
  });

  testWidgets('the start button starts, and the rest of the card opens steps', (tester) async {
    var started = 0, opened = 0;
    await tester.pumpWidget(_host(_card(onStart: () => started++, onSteps: () => opened++)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start Push day'));
    expect((started, opened), (1, 0));
    await tester.tap(find.byType(TrackProgress));
    expect((started, opened), (1, 1));
  });

  testWidgets('no steps, no goal, a huge count and large text all fit a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (steps, goal) in [(0, 0), (123456, 10000)]) {
      await tester.pumpWidget(_host(_card(steps: steps, goal: goal), textScale: 1.6));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$steps of $goal');
    }
  });

  testWidgets('the live dot breathes only while live, and never with reduced motion', (tester) async {
    await tester.pumpWidget(_host(const LiveDot()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(_host(const LiveDot(on: false)));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(_host(const LiveDot(), still: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a sign-up choice with a photo is one button that says what it is', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(RoleChoiceCard(
      onInk: false,
      photo: 'assets/images/auth_owner.webp',
      icon: Icons.store,
      title: 'I\'m a Gym Owner',
      body: 'Members and payments.',
      onTap: () => taps++,
    )));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('I\'m a Gym Owner. Members and payments.'), findsOneWidget);
    await tester.tap(find.byType(RoleChoiceCard));
    expect(taps, 1);
  });

  test('no garbled characters in the app, such as a broken rupee sign', () {
    final garbled = RegExp('\u00e2\u201a\u00b9|\u00e2\u20ac|\u00c2\u00b7|\u00c3[\u0080-\u00bf]');
    final bad = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') || f.path.endsWith('.arb'))
          if (garbled.hasMatch(f.readAsStringSync())) f.path,
    ];
    expect(bad, isEmpty);
  });
}
