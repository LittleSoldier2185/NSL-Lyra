import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nsl_ui/nsl_ui.dart' show NslModeChoice, NslThemeController, NslThemeStore;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'data/theme_prefs.dart';
import 'providers.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final themes = await _loadThemes(args);
  runApp(ProviderScope(
    overrides: [themeControllerProvider.overrideWithValue(themes)],
    child: const NslApp(),
  ));
}

/// The shared theme store. `--safe-mode` skips user themes entirely (built-in theme only: the way out of a bad theme).
/// Windows: theme files live in Documents\NSL\Themes, shared with the other NSL apps and the NSL Launcher (live updates).
/// Android: no sharing and no Launcher — each app has its own private folder and themes arrive by importing a `.nslt` file.
/// Any failure = built-in theme, never a failed launch.
Future<NslThemeController?> _loadThemes(List<String> args) async {
  if (args.contains('--safe-mode')) return null;
  try {
    final store = Platform.isAndroid
        ? NslThemeStore(Directory(p.join((await getApplicationSupportDirectory()).path, 'NSL')))
        : NslThemeStore.standard(documents: await getApplicationDocumentsDirectory());
    final c = NslThemeController(store);
    await c.reload();
    // One-time move of the old light/night choice (theme_prefs.json) into the shared settings.
    if (c.appearance.mode == NslModeChoice.system) {
      final old = await ThemePrefs().load();
      if (old != ThemeMode.system) {
        await c.setAppearance(c.appearance.withMode(old == ThemeMode.dark ? NslModeChoice.dark : NslModeChoice.light));
        await ThemePrefs().save(ThemeMode.system); // moved: never migrate twice (a later "system" choice must stick)
      }
    }
    if (!Platform.isAndroid) c.startWatching();
    return c;
  } catch (_) {
    return null;
  }
}
