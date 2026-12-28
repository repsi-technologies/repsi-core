import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app/routes/app_router.dart';
import 'app/theme/app_theme.dart';
import 'app/theme/app_typography.dart';
import 'core/localization/locale_provider.dart';
import 'core/providers/session_reset.dart';
import 'core/providers/smooth_cache.dart';
import 'core/providers/storage_provider.dart';
import 'core/providers/theme_provider.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/views/support_mode.dart';
import 'features/notifications/views/notification_bell.dart';
import 'l10n/l10n.dart';
import 'shared/navigation/repsi_adaptive_scaffold.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Real URLs on the web (/members/42, not /#/members/42): Caddy already falls back to index.html.
  usePathUrlStrategy();
  try {
    await dotenv.load(fileName: 'assets/.env');
  } catch (e) {
    debugPrint('dotenv load skipped, using built-in defaults: $e');
  }
  final prefs = await SharedPreferences.getInstance();
  // The bundled fonts are under the Open Font License, which asks for the notice to travel with them.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Anek'], await rootBundle.loadString('assets/fonts/OFL-Anek.txt'));
    yield LicenseEntryWithLineBreaks(['IBM Plex Sans'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const RepsiApp(),
  ));
}

class RepsiApp extends ConsumerWidget {
  const RepsiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Signing out, expiring or switching accounts must not leak cached data to the next user.
    ref.listen(authProvider.select((s) => s.user?.id), (previous, next) {
      if (previous != null && previous != next) resetSessionProviders(ref);
    });
    // Another gym, or personal mode, for the same person: forget the pages kept for the last one.
    ref.listen(
      authProvider.select((s) => (s.user?.id, s.activeWorkspaceId, s.user?.workspaceId, s.user?.role, s.user?.fitnessMode)),
      (previous, next) => clearSmoothCache(),
    );
    final themeMode = ref.watch(themeNotifierProvider);
    // Changing the language rebuilds the whole tree in place: no restart needed.
    final language = ref.watch(localeNotifierProvider);
    final fallback = AppTypography.scriptFallback(language.code);
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Repsi',
      debugShowCheckedModeBanner: false,
      locale: language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTypography.withScriptFallback(AppTheme.light(), fallback),
      darkTheme: AppTypography.withScriptFallback(AppTheme.dark(), fallback),
      themeMode: themeMode.toThemeMode(),
      routerConfig: router,
      builder: (context, child) => DefaultTextStyle.merge(
        style: TextStyle(fontFamilyFallback: fallback),
        child: RepsiWideNavFrame(
          prefs: ref.watch(sharedPreferencesProvider),
          child: NotificationAlertsHost(
            onOpen: (route) => router.push(route),
            child: SupportBanner(child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
    );
  }
}

typedef MyApp = RepsiApp;
