import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/features/activity/engine/polyline_codec.dart';
import 'package:mobile/features/activity/engine/track_point.dart';
import 'package:mobile/features/activity/views/share_cards_view.dart';
import 'package:mobile/features/activity/widgets/activity_stats.dart';
import 'package:mobile/features/activity/widgets/pace_insights.dart';
import 'package:mobile/features/activity/widgets/share_cards.dart';

/// Set SHARE_CARD_DIR to look at the pictures these tests make.
final _outDir = Platform.environment['SHARE_CARD_DIR'];

final _route = <LatLngPair>[
  for (var i = 0; i <= 120; i++)
    (lat: 11.0 + 0.006 * math.sin(i / 120 * 2 * math.pi) + 0.0008 * math.sin(i / 5), lng: 77.0 + 0.008 * math.cos(i / 120 * 2 * math.pi) + 0.0006 * math.cos(i / 7)),
];

const _paces = [312, 305, 298, 321, 334, 301, 289, 310];

Map<String, dynamic> _run({List<int> paces = _paces, String title = 'Morning run'}) => {
      'id': 'a1',
      'title': title,
      'activity_type': 'running',
      'started_at': '2026-12-28T00:40:00Z',
      'distance_meters': paces.length * 1000 + 210,
      'moving_seconds': paces.fold<int>(0, (a, b) => a + b) + 60,
      'avg_pace_sec_per_km': 309,
      'hide_route_ends_m': 200,
      'splits': [
        for (var i = 0; i < paces.length; i++) {'index': i + 1, 'distance_m': 1000, 'seconds': paces[i], 'elevation_delta_m': i.isEven ? 3 : -4},
        {'index': paces.length + 1, 'distance_m': 210, 'seconds': 60},
      ],
    };

void main() {
  late List<(String, Uint8List)> shared;
  late List<(String, Uint8List)> saved;
  var allowSaving = true;
  var canShare = true;

  Future<void> pump(WidgetTester tester, Widget home, {Size size = const Size(390, 844)}) async {
    shared = [];
    saved = [];
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        imageSharerProvider.overrideWithValue((png, name, _) async {
          if (canShare) shared.add((name, png));
          return canShare;
        }),
        imageSaverProvider.overrideWithValue((png, name) async {
          if (allowSaving) saved.add((name, png));
          return allowSaving;
        }),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: home),
    ));
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
  }

  Future<ui.Image> share(WidgetTester tester, String saveAs) async {
    final before = shared.length;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.text('Share picture'));
      for (var i = 0; i < 100 && shared.length == before; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();
    final png = shared.last.$2;
    if (_outDir != null) File('$_outDir/$saveAs.png').writeAsBytesSync(png);
    return (await tester.runAsync(() async => (await (await ui.instantiateImageCodec(png)).getNextFrame()).image))!;
  }

  testWidgets('a start time without a zone is UTC, as the API sends it', (tester) async {
    // 20:00 UTC is already the next morning in India.
    await pump(tester, ActivityShareView(activity: {..._run(), 'started_at': '2026-12-27T20:00:00'}, route: _route));
    await tester.tap(find.text('Pace').last);
    await tester.pumpAndSettle();
    expect(find.text(DateFormat('EEE, d MMM yyyy').format(DateTime.utc(2026, 12, 27, 20).toLocal())), findsOneWidget);
  });

  testWidgets('each card is shared as a story-sized picture and the sticker is see-through', (tester) async {
    await pump(tester, ActivityShareView(activity: _run(), route: _route));
    expect(find.text('Start and finish are left out.'), findsOneWidget);
    final sticker = await share(tester, 'sticker');
    expect((sticker.width, sticker.height), (1080, 1920));
    final rgba = (await tester.runAsync(() => sticker.toByteData()))!;
    expect(rgba.getUint8(3), 0, reason: 'corner must be transparent');
    for (final name in ['Pace', 'Route']) {
      await tester.tap(find.widgetWithText(ChoiceChip, name));
      await tester.pumpAndSettle();
      final img = await share(tester, name.toLowerCase());
      expect((img.width, img.height), (1080, 1920));
      expect((await tester.runAsync(() => img.toByteData()))!.getUint8(3), 255);
    }
    expect(shared.map((s) => s.$1), ['repsi-sticker.png', 'repsi-pace.png', 'repsi-route.png']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('save to phone keeps the picture, and says so when it may not', (tester) async {
    for (final allowed in [true, false]) {
      allowSaving = allowed;
      await pump(tester, ActivityShareView(activity: _run(), route: _route, savedMessage: 'Activity saved.'), size: const Size(360, 640));
      expect(find.text('Activity saved.'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      final said = allowed ? find.text('Saved to your photos.') : find.textContaining('needs permission');
      await tester.runAsync(() async {
        await tester.tap(find.text('Save to phone'));
        for (var i = 0; i < 60 && said.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      });
      expect(said, findsOneWidget);
      expect(saved.length, allowed ? 1 : 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
    allowSaving = true;
  });

  testWidgets('the route can be left out, which also drops the route card', (tester) async {
    await pump(tester, ActivityShareView(activity: _run(), route: _route), size: const Size(360, 640));
    expect(find.text('Route'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Route'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long runs and long titles still fit', (tester) async {
    await pump(tester, ActivityShareView(activity: _run(paces: [for (var i = 0; i < 42; i++) 300 + i], title: 'Chennai Marathon with the whole running club and friends')));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Pace'));
    await tester.pumpAndSettle();
    await share(tester, 'pace-marathon');
    expect(find.text('1–3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('monthly recap', (tester) async {
    await pump(
      tester,
      const ShareCardsView(cards: [
        ShareCard(
          'Month',
          MonthlyRecapCard(
            month: 'December 2026',
            noun: 'runs',
            bucket: {'distance_m': 92400, 'moving_s': 28900, 'count': 16, 'avg_pace_sec_per_km': 313},
            before: {'distance_m': 74100, 'moving_s': 24000, 'count': 13, 'avg_pace_sec_per_km': 325},
          ),
        ),
      ]),
    );
    expect(find.text('+18.3 km · 12 s/km faster'), findsOneWidget);
    await share(tester, 'month');
    expect(tester.takeException(), isNull);
  });

  testWidgets('pace view: extremes, same route and per-km change', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final splits = [for (final s in _run()['splits'] as List) SplitRow.fromJson(Map<String, dynamic>.from(s as Map))];
    final before = [for (final s in splits) SplitRow(s.index, s.distance, s.seconds + (s.index == 1 ? -6 : 9), null)];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: ListView(padding: const EdgeInsets.all(20), children: [
          PaceCallouts(splits: splits),
          SplitsTable(splits: splits, before: before),
          const SameRouteCard(pace: 309, data: {
            'count': 3,
            'previous': {'id': 'p', 'performed_on': '2026-12-21', 'avg_pace_sec_per_km': 321},
            'best': {'id': 'b', 'performed_on': '2026-11-30', 'avg_pace_sec_per_km': 305},
          }),
        ]),
      ),
    ));
    expect(find.text('Km 7'), findsOneWidget);
    expect(find.text('Km 5'), findsOneWidget);
    expect(find.text('+6 s'), findsOneWidget);
    expect(find.text('−9 s'), findsNWidgets(7));
    expect(find.text('12 s/km faster than last time'), findsOneWidget);
    expect(find.text('Best (30 Nov)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('trimming hides both ends and never leaves a stub', () {
    final cut = trimRouteEnds(_route, 200);
    double gap(LatLngPair a, LatLngPair b) => haversineMeters(a.lat, a.lng, b.lat, b.lng);
    expect(cut.length, lessThan(_route.length));
    expect(gap(cut.first, _route.first), greaterThan(100));
    expect(trimRouteEnds(_route.sublist(0, 3), 200), isEmpty);
    expect(trimRouteEnds(_route, 0), _route);
  });
}
