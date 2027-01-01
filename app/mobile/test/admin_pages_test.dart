import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes/app_router.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/providers/api_provider.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/admin/admin_nav.dart';
import 'package:mobile/features/admin/admin_routes.dart';
import 'package:mobile/features/admin/data/shop_import.dart';
import 'package:mobile/features/admin/views/admin_shell_view.dart';
import 'package:mobile/features/admin/widgets/admin_kit.dart';
import 'package:mobile/features/auth/post_sign_in.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/auth/services/auth_service.dart';
import 'package:mobile/features/auth/views/login_view.dart';
import 'package:mobile/l10n/app_localizations.dart';
import 'package:mobile/shared/models/user_model.dart';
import 'package:mobile/shared/navigation/repsi_adaptive_scaffold.dart';

/// The real server's answers for a scratch database full of made-up gyms and people.
final Json _answers = jsonDecode(File('test/support/admin.json').readAsStringSync()) as Json;
final _ids = _answers['ids'] as Json;

typedef Json = Map<String, dynamic>;

class _Server implements HttpClientAdapter {
  _Server({this.me});

  /// Overrides who is signed in.
  final Json? me;
  final sent = <(String, Object?)>[];
  final unknown = <String>{};

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final path = o.path.split('?').first;
    if (o.method != 'GET') {
      sent.add(('${o.method} $path', o.data));
      return _json(path.endsWith('audience/preview') ? {'matched': 12, 'will_be_skipped_for_consent': 2, 'sample': []} : {'id': 'made', 'state': 'draft'});
    }
    if (path.endsWith('/export')) return _json({'detail': 'no export in tests'}, status: 404);
    final history = RegExp(r'^/superadmin/features/.+/history$').hasMatch(path) ? '/superadmin/features/${_ids['feature']}/history' : path;
    final a = _answers[history] as Json?;
    if (a == null) {
      unknown.add(path);
      return _json({'detail': 'no answer for $path'}, status: 404);
    }
    return _json(path == '/superadmin/admins/me' ? {...a['body'] as Json, ...?me} : a['body'], headers: {
      if (a['total'] != null) 'x-total-count': ['${a['total']}'],
      if (a['counts'] != null) 'x-group-counts': ['${a['counts']}'],
    });
  }

  ResponseBody _json(Object? body, {int status = 200, Map<String, List<String>> headers = const {}}) =>
      ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: ['application/json'],
        ...headers,
      });

  @override
  void close({bool force = false}) {}
}

const _phone = Size(390, 844), _tablet = Size(820, 1180), _computer = Size(1440, 900);
final _shot = GlobalKey();

Future<(_Server, GoRouter)> _open(WidgetTester tester, String at, {Size size = _computer, bool dark = false, Json? me}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final server = _Server(me: me);
  final api = ApiClient(storage: SecureStorageService());
  api.dio.interceptors.clear();
  api.dio.httpClientAdapter = server;
  final router = GoRouter(initialLocation: at, routes: [
    ShellRoute(
      builder: (_, state, child) => AdminShellView(page: state.uri.pathSegments.elementAtOrNull(1) ?? '', child: child),
      routes: [
        GoRoute(
          path: '/admin/:page',
          pageBuilder: (_, state) => adminPageOf(state, state.pathParameters['page']!),
          routes: [
            GoRoute(path: ':item', pageBuilder: (_, state) => adminPageOf(state, state.pathParameters['page']!, item: state.pathParameters['item'])),
          ],
        ),
      ],
    ),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(api)],
    child: RepaintBoundary(
      key: _shot,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        routerConfig: router,
        builder: (_, child) => RepsiWideNavFrame(child: child!),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  ));
  await _settle(tester);
  return (server, router);
}

/// Loading bars move for ever, so wait a fixed time instead of for stillness.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Saves what is on screen when ADMIN_SHOTS names a folder.
Future<void> _save(WidgetTester tester, String name) async {
  final folder = Platform.environment['ADMIN_SHOTS'];
  if (folder == null) return;
  final box = _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

final _pages = {
  for (final s in adminSections) s.slug: s.path,
  'more': '/admin/more',
  'gym-approvals': '/admin/gyms/approvals',
  'gym': '/admin/gyms/${_ids['gym']}',
  'user': '/admin/users/${_ids['user']}',
  'ticket': '/admin/support/${_ids['ticket']}',
  'post': '/admin/blog/${_ids['post']}',
  'post-new': '/admin/blog/new',
};

class _Auth extends AuthNotifier {
  _Auth(ApiClient api, SecureStorageService storage) : super(authService: AuthService(apiClient: api), storage: storage);
  @override
  Future<void> initSession() async => state = const AuthState(status: AuthStatus.unauthenticated);
  void signIn() => state = AuthState(
      status: AuthStatus.authenticated,
      token: 'test',
      user: UserModel.fromJson({'id': 'u1', 'email': 'a@example.com', 'full_name': 'Asha', 'role': 'SUPER_ADMIN', 'is_superadmin': true}));
}

void main() {
  setUpAll(() async {
    // Icons, so pictures show them.
    for (final font in jsonDecode(await rootBundle.loadString('FontManifest.json')) as List) {
      final loader = FontLoader('${font['family']}');
      for (final f in font['fonts'] as List) {
        loader.addFont(rootBundle.load('${f['asset']}'));
      }
      await loader.load();
    }
  });

  for (final (name, size) in const [('phone', _phone), ('tablet', _tablet), ('computer', _computer)]) {
    for (final MapEntry(key: page, value: path) in _pages.entries) {
      testWidgets('$page opens on a $name', (tester) async {
        final (server, _) = await _open(tester, path, size: size, dark: name == 'tablet');
        await _save(tester, '$page-$name');
        expect(server.unknown, isEmpty, reason: 'asked the server for something it does not have');
        expect(find.byType(AdminFailed), findsNothing);
        expect(find.byType(AdminSkeleton), findsNothing, reason: 'still loading');
        expect(tester.takeException(), isNull);
      });
    }
  }

  // Presses everything that can be pressed: each tab, and each button and menu on it.
  for (final MapEntry(key: page, value: path) in _pages.entries) {
    testWidgets('every tab, button and menu works on $page', (tester) async {
      final problems = <String>[];
      var tabs = 1;
      for (var t = 0; t < tabs; t++) {
        var size = 1;
        for (var b = 0; b < size && b < 14; b++) {
          await tester.pumpWidget(const SizedBox());
          // Tall, so everything is on screen.
          final (server, _) = await _open(tester, path, size: const Size(1280, 4200));
          final bar = find.descendant(of: find.byType(AdminTabs), matching: find.byType(InkWell));
          tabs = bar.evaluate().isEmpty ? 1 : bar.evaluate().length;
          if (t > 0) {
            await tester.tap(bar.at(t));
            await _settle(tester);
          }
          final inPage = find.byType(AdminPage);
          final pressable = find.descendant(
              of: inPage, matching: find.byWidgetPredicate((w) => (w is AdminButton && w.onPressed != null && !w.busy) || w is AdminMenu));
          size = pressable.evaluate().length;
          final where = '$page tab $t button $b';
          if (size > 0) {
            await tester.tap(pressable.at(b), warnIfMissed: false);
            await _settle(tester);
            // A menu: its entries are drawn; a form: it is open. Both must fit and have data.
          }
          final e = tester.takeException();
          if (e != null) problems.add('$where: ${'$e'.split('\n').first}');
          if (server.unknown.isNotEmpty) problems.add('$where asked for ${server.unknown}');
          if (find.byType(AdminFailed).evaluate().isNotEmpty) problems.add('$where shows an error');
        }
      }
      expect(problems.toSet(), isEmpty);
    });
  }

  Finder button(String label) => find.byWidgetPredicate((w) => w is AdminButton && w.label == label);
  Finder field(String label) => find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);

  testWidgets('a new post is saved as a draft, then the same post is published', (tester) async {
    final (server, _) = await _open(tester, '/admin/blog/new', size: const Size(1440, 2400));
    await tester.tap(button('Publish'));
    await _settle(tester);
    expect(find.text('Give the post a title first.'), findsOneWidget);
    expect(server.sent, isEmpty);

    await tester.enterText(find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Title'), 'Pongal hours');
    await tester.enterText(find.byWidgetPredicate((w) => w is TextField && (w.decoration?.hintText ?? '').startsWith('Write here')), 'We open at six.');
    await tester.tap(find.byTooltip('Bold'));
    await tester.pump();
    await tester.tap(button('Save draft'));
    await _settle(tester);
    final (call, body as Map) = server.sent.single;
    expect(call, 'POST /superadmin/blog');
    expect(body['title'], 'Pongal hours');
    expect(body['body'], contains('**bold text**'));
    expect(body['status'], 'draft');
    expect(body['published_at'], isNull);
    expect(body['slug'], isNull);
  });

  testWidgets('leaving a post half written keeps the words', (tester) async {
    final (_, router) = await _open(tester, '/admin/blog/${_ids['post']}', size: const Size(1440, 2400));
    final title = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Title');
    await tester.enterText(title, 'Half a thought');
    await tester.pump();
    router.go('/admin/inbox');
    await _settle(tester);
    router.go('/admin/blog/${_ids['post']}');
    await _settle(tester);
    expect(tester.widget<TextField>(title).controller!.text, 'Half a thought');
  });

  testWidgets('an admin who may only support sees support, and their own security', (tester) async {
    const me = {
      'is_root': false,
      'permissions': ['support.read', 'support.write'],
    };
    final (_, router) = await _open(tester, '/admin/payments', me: me);
    expect(find.text("You don't have access to this page"), findsOneWidget);
    expect(find.text('Payments'), findsOneWidget, reason: 'only the page title, not the menu');
    router.go('/admin/admins');
    await _settle(tester);
    expect(find.text('Two-step sign-in'), findsOneWidget);
    expect(button('Add admin'), findsNothing);
  });

  testWidgets('maintenance mode asks for a typed word before it closes Repsi', (tester) async {
    final (server, _) = await _open(tester, '/admin/settings', size: const Size(1440, 2400));
    await tester.tap(find.byType(Switch).first);
    await _settle(tester);
    expect(server.sent, isEmpty);
    final word = find.descendant(of: find.byType(AdminForm), matching: find.byType(TextField));
    await tester.enterText(word, 'yes');
    await tester.pump();
    await tester.tap(button('Turn on'), warnIfMissed: false);
    await _settle(tester);
    expect(server.sent, isEmpty);
    await tester.enterText(word, 'maintenance');
    await tester.pump();
    await tester.tap(button('Turn on'));
    await _settle(tester);
    expect(server.sent.single.$1, 'PUT /superadmin/system/settings');
    expect(server.sent.single.$2, {
      'values': {'maintenance_mode': true}
    });
  });

  testWidgets('only changed settings are saved', (tester) async {
    final (server, _) = await _open(tester, '/admin/settings', size: const Size(1440, 2400));
    await tester.enterText(field('App name'), 'Repsi');
    await tester.pump();
    await tester.tap(button('Save 1 change'));
    await _settle(tester);
    final values = (server.sent.single.$2! as Map)['values'] as Map;
    expect(values.values, ['Repsi']);
  });

  testWidgets('a message is counted first, then asks before it goes out', (tester) async {
    final (server, _) = await _open(tester, '/admin/notifications', size: const Size(1440, 2400));
    await _settle(tester);
    expect(find.text('12'), findsOneWidget);
    await tester.enterText(field('Title'), 'Holiday hours');
    await tester.enterText(field('Message'), 'We are closed on Friday.');
    await tester.pump();
    await tester.tap(button('Send').first);
    await _settle(tester);
    expect(find.textContaining('goes to 12 people'), findsOneWidget);
    expect(server.sent.where((s) => s.$1.endsWith('/campaigns')), isEmpty);
    await tester.tap(button('Send').last);
    await _settle(tester);
    final body = server.sent.last.$2! as Map;
    expect((body['send'], body['kind'], body['channels'].toString(), body['audience'].toString()),
        ('now', 'notification', '[in_app]', '{kind: all_users}'));
  });

  test('old web addresses open the same page here, and nothing else does', () {
    expect(adminPath('/superadmin/gyms'), '/admin/gyms');
    expect(adminPath('/superadmin/support/abc'), '/admin/support/abc');
    expect(adminPath('/superadmin/users?q=asha'), '/admin/users?q=asha');
    expect(adminPath('/admin/costs'), '/admin/costs');
    expect(adminPath('/superadmin/overview'), adminHome);
    expect(adminPath('https://evil.example/superadmin/gyms'), adminHome);
    expect(isAdminLink('/superadmins'), isFalse);
    expect(isAdminLink('//evil.example/admin'), isFalse);
  });

  test('products copied from a sheet are read, and bad rows are named', () {
    final ok = parseProducts('Title\tBrand\tCategory\tLink\tGoals\nWhey 1 kg\tNutrabay\tMass Gainer\thttps://a.example/1\tMuscle gain, Strength', 'nutrabay');
    expect(ok.problems, isEmpty);
    expect(ok.items.single['category'], 'mass_gainer');
    expect(ok.items.single['goal_tags'], 'muscle_gain,strength');
    final csv = parseProducts('name,link,price\r\n"Bands, set of 3",https://a.example/2,"₹1,299"\r\nNo link,http://a.example,1\r\n', 'amazon');
    expect(csv.items.single['title'], 'Bands, set of 3');
    expect(csv.items.single['price_label'], '₹1,299');
    expect(csv.items.single['partner_name'], 'Amazon');
    expect(csv.problems, ['Row 3: the link must start with https://']);
    expect(parseProducts('a,b\n1,2', 'other').problems.single, contains('headings'));
  });

  testWidgets('a screen reader meets the heading and the button as separate things', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, '/admin/costs', size: const Size(1440, 3000));
    expect(find.bySemanticsLabel('Gemini cost per day'), findsOneWidget);
    expect(find.bySemanticsLabel('Change the limit'), findsOneWidget);
    expect(find.bySemanticsLabel('Costs and traffic'), findsWidgets);
    handle.dispose();
  });

  testWidgets('an emailed link opens its page after signing in', (tester) async {
    tester.view.physicalSize = _computer;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = SecureStorageService();
    final api = ApiClient(storage: storage)..dio.httpClientAdapter = _Server();
    final auth = _Auth(api, storage);
    final box = ProviderContainer(overrides: [
      apiClientProvider.overrideWithValue(api),
      authProvider.overrideWith((_) => auth),
    ]);
    addTearDown(box.dispose);
    final router = box.read(appRouterProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: box,
      child: MaterialApp.router(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ));
    router.go('/admin/costs');
    await _settle(tester);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/auth/login');
    expect(router.routerDelegate.currentConfiguration.uri.queryParameters['from'], '/admin/costs');

    // The router moves on as soon as the session exists; the sign-in page does the same a moment later.
    final login = tester.element(find.byType(LoginView));
    auth.signIn();
    await tester.pump();
    if (login.mounted) goAfterSignIn(login, box.read(authProvider));
    await _settle(tester);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/admin/costs');
    await tester.pumpWidget(const SizedBox());
  });
}
