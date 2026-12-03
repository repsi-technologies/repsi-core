import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile/app/routes/route_names.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/files/file_export.dart';
import 'package:mobile/features/auth/post_sign_in.dart';
import 'package:mobile/shared/navigation/repsi_adaptive_scaffold.dart';
import 'package:mobile/shared/navigation/repsi_bottom_nav.dart';
import 'package:mobile/shared/widgets/repsi_data_table.dart';

Widget _app(Widget child, Size size) => MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(theme: AppTheme.light(), home: child),
    );

const _items = [
  RepsiNavItem(icon: LucideIcons.house, label: 'Home'),
  RepsiNavItem(icon: LucideIcons.users, label: 'Members'),
];

void main() {
  group('return-to links', () {
    test('keeps in-app pages with their query', () {
      expect(RouteNames.returnToTarget('/members/42?tab=payments'),
          '/members/42?tab=payments');
    });

    test('rejects other origins, auth pages and loops', () {
      for (final bad in [
        null,
        '',
        'members',
        '//evil.com/x',
        '/\\evil.com',
        'https://evil.com',
        '/',
        '/splash',
        '/onboarding',
        '/auth/login',
      ]) {
        expect(RouteNames.returnToTarget(bad), isNull, reason: '$bad');
      }
    });

    test('a remembered page is used once and unsafe ones are ignored', () {
      takeReturnTo();
      rememberReturnTo('//evil.com');
      expect(takeReturnTo(), isNull);
      rememberReturnTo('/members/9');
      expect(takeReturnTo(), '/members/9');
      expect(takeReturnTo(), isNull);
    });

    test('withReturnTo encodes the target and drops unsafe ones', () {
      final url = RouteNames.withReturnTo('/auth/login', Uri.parse('/members/7?q=a b'));
      expect(RouteNames.returnTo(Uri.parse(url)), '/members/7?q=a%20b');
      expect(RouteNames.withReturnTo('/auth/login', Uri.parse('/auth/signup')), '/auth/login');
    });
  });

  group('CSV export', () {
    test('quotes, escapes and neutralises formulas', () {
      final bytes = encodeCsv(
        ['Name', 'Note'],
        [
          ['Asha, K', 'said "hi"'],
          ['=HYPERLINK("x")', null],
        ],
      );
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]); // UTF-8 BOM for Excel
      expect(
        utf8.decode(bytes.sublist(3)),
        'Name,Note\r\n"Asha, K","said ""hi"""\r\n"\'=HYPERLINK(""x"")",',
      );
    });
  });

  group('adaptive shell', () {
    Widget shell(Size size, {int index = 0, ValueChanged<int>? onTap}) => _app(
          RepsiAdaptiveScaffold(
            currentIndex: index,
            onTap: onTap ?? (_) {},
            customItems: _items,
            body: const Text('page'),
          ),
          size,
        );

    testWidgets('phone uses the bottom bar', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(shell(const Size(390, 844)));
      expect(find.byType(RepsiBottomNav), findsOneWidget);
      expect(find.byType(RepsiSideNav), findsNothing);
    });

    testWidgets('desktop uses the labelled sidebar', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      int? tapped;
      await tester.pumpWidget(shell(const Size(1440, 900), onTap: (i) => tapped = i));
      expect(find.byType(RepsiBottomNav), findsNothing);
      final side = tester.widget<RepsiSideNav>(find.byType(RepsiSideNav));
      expect(side.extended, isTrue);
      await tester.tap(find.text('Members'));
      expect(tapped, 1);
    });

    testWidgets('sidebar shows shortcuts and caps the page width', (tester) async {
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var opened = false;
      await tester.pumpWidget(_app(
        RepsiAdaptiveScaffold(
          currentIndex: 0,
          onTap: (_) {},
          customItems: _items,
          maxBodyWidth: 900,
          sideLinks: [
            RepsiSideLink(icon: LucideIcons.bell, label: 'Alerts', onTap: () => opened = true),
          ],
          body: const SizedBox.expand(key: Key('body')),
        ),
        const Size(1600, 900),
      ));
      expect(tester.getSize(find.byKey(const Key('body'))).width, 900);
      await tester.tap(find.text('Alerts'));
      expect(opened, isTrue);
    });

    testWidgets('tablet uses the icon rail', (tester) async {
      tester.view.physicalSize = const Size(800, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(shell(const Size(800, 1100)));
      expect(tester.widget<RepsiSideNav>(find.byType(RepsiSideNav)).extended, isFalse);
    });
  });

  group('data table', () {
    final rows = List.generate(3, (i) => {'id': 'm$i', 'name': 'Member $i'});

    Widget table({
      Set<String> selected = const {},
      ValueChanged<Set<String>>? onSelect,
      void Function(String, bool)? onSort,
      ValueChanged<int>? onPage,
      int page = 1,
    }) =>
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: RepsiDataTable<Map<String, String>>(
                columns: [
                  RepsiColumn(label: 'Name', sortKey: 'name', cell: (_, r) => Text(r['name']!)),
                ],
                rows: rows,
                rowId: (r) => r['id']!,
                sortKey: 'name',
                onSort: onSort,
                selected: selected,
                onSelectionChanged: onSelect,
                page: page,
                pageSize: 3,
                total: 7,
                onPageChanged: onPage,
              ),
            ),
          ),
          const Size(1280, 800),
        );

    testWidgets('renders rows, sorts, pages and selects all', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      String? sorted;
      bool? asc;
      int? page;
      Set<String>? selection;
      await tester.pumpWidget(table(
        onSort: (k, a) {
          sorted = k;
          asc = a;
        },
        onPage: (p) => page = p,
        onSelect: (s) => selection = s,
      ));

      expect(find.text('Member 2'), findsOneWidget);
      expect(find.text('1–3 of 7'), findsOneWidget);

      await tester.tap(find.text('NAME'));
      expect(sorted, 'name');
      expect(asc, isFalse); // already sorted ascending → flips

      await tester.tap(find.byTooltip('Next page'));
      expect(page, 2);

      await tester.tap(find.byType(Checkbox).first);
      expect(selection, {'m0', 'm1', 'm2'});
    });
  });
}
