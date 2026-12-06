import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:game_core/game_core.dart' as gc;

import 'l10n/strings.dart';
import 'screens/home_screen.dart';
import 'services/push_service.dart';
import 'services/settings_service.dart';
import 'services/stats_service.dart';
import 'theme/pk_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Settings (UI language) and push are independent — run them concurrently
  // so cold start pays their max, not their sum. Push is optional: it yields
  // no service on desktop or without the Firebase config files (README
  // "Push notifications").
  final settingsReady = SettingsService.init();
  final pushReady = PushService.init();
  // Local statistics: loaded alongside, needed only once a game saves.
  final statsReady = StatsService.init();
  // Resolves the UI language before the first frame: stored choice, or the
  // device language (German → German, everything else → English).
  await settingsReady;
  // Engine messages (ActionException, …) follow the UI language —
  // presentation only, the deterministic rules never read this.
  gc.messageLocale = appLocale.value;
  appLocale.addListener(() => gc.messageLocale = appLocale.value);
  await pushReady;
  await statsReady;
  runApp(const PcKaiserApp());
}

class PcKaiserApp extends StatelessWidget {
  const PcKaiserApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: appLocale,
      builder: (context, _, _) => MaterialApp(
        title: tr('appTitle'),
        // Framework texts (tooltips like "Back", screen-reader labels,
        // text-selection menus) follow the in-app language, not the device.
        locale: Locale(appLocale.value),
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: pkTheme(),
        // NOT const: a const HomeScreen is canonicalized to one identical
        // instance, so Flutter skips its rebuild when the locale changes
        // and the home screen keeps showing the old language until the
        // next navigation.
        home: HomeScreen(),
      ),
    );
  }
}
