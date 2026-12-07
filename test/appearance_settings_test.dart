// Lyra รองรับ nsl_ui ครบ: หน้าตั้งค่าธีม/สีเน้น, โหมดสว่าง-มืดจากตัวควบคุม, มุมโค้ง/ตัวอักษร/density ตามธีม,
// และ guard กันค่าสี/มุมโค้งตายตัวกลับเข้ามาใน lib/ui
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nsl_ui/nsl_ui.dart' as nsl;
import 'package:nsl_writer_tools/app.dart';
import 'package:nsl_writer_tools/data/database.dart';
import 'package:nsl_writer_tools/data/repository.dart';
import 'package:nsl_writer_tools/data/seed.dart';
import 'package:nsl_writer_tools/data/theme_prefs.dart';
import 'package:nsl_writer_tools/providers.dart';
import 'package:nsl_writer_tools/theme.dart';
import 'package:nsl_writer_tools/ui/backup_actions.dart';

/// Removes the tree and lets pending timers (tooltips, ink) finish before the test ends.
Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  tearDown(() => C.p = Palette.light);

  group('รูปทรง / ตัวอักษร / density ตามธีม', () {
    const big = nsl.NslThemeSpec(
      id: 'big',
      name: 'Big',
      extendsId: nsl.kBuiltinLyraPaperId,
      radius: {'md': 16},
      scale: 1.2,
      density: nsl.NslDensity.compact,
    );

    test('ธีมเริ่มต้น: มุมโค้ง/ขนาดตัวอักษรเท่าเดิม (ไม่เปลี่ยนหน้าตา)', () {
      C.p = Palette.light;
      expect(R.of(8), 8);
      expect(R.of(4), 4);
      expect(R.of(999), 999);
      expect(T.ui(14).fontSize, 15, reason: '_f(14) = 15 เดิม');
      expect(buildTheme(Palette.light).visualDensity, ThemeData().visualDensity);
    });

    test('ธีมที่ปรับ shape/scale/density: R, T และ buildTheme ตาม', () {
      final p = paletteFor(Brightness.light, theme: big);
      C.p = p;
      expect(R.of(8), 16, reason: 'md 8→16 = ตัวคูณ 2');
      expect(R.of(4), 8);
      expect(R.of(999), 999, reason: 'pill ต้องยังเป็น pill');
      expect(T.ui(14).fontSize, closeTo(15 * 1.2, 1e-9));
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final desktop = buildTheme(p);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final phone = buildTheme(p);
      debugDefaultTargetPlatformOverride = null;
      expect(desktop.visualDensity.vertical, lessThan(0), reason: 'compact บน PC');
      expect(phone.visualDensity, VisualDensity.standard, reason: 'จอสัมผัส: compact ถูกยกเป็น normal (พื้นที่แตะ)');
      final t = desktop;
      expect(t.textTheme.bodyMedium!.fontSize, closeTo(14 * 1.2, 1e-9));
    });
  });

  test('guard: lib/ui ไม่มี BorderRadius.circular(…) หรือ Color(0x…) ตายตัวอีก', () {
    final bad = <String>[];
    for (final f in Directory('lib/ui').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final text = f.readAsStringSync();
      if (text.contains('BorderRadius.circular(')) bad.add('${f.path}: BorderRadius.circular');
      if (RegExp(r'Color\(0x').hasMatch(text)) bad.add('${f.path}: Color(0x');
    }
    expect(bad, isEmpty, reason: 'ใช้ R.c(..) และสีจาก C / C.p แทน');
  });

  group('หน้าตั้งค่า (SettingsPanel) กับตัวควบคุมธีม', () {
    Future<nsl.NslThemeController> pumpSettings(WidgetTester tester, {bool withController = true, Size size = const Size(520, 900)}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = nsl.NslThemeController(nsl.NslMemoryThemeStorage());
      await tester.runAsync(c.reload);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          themeControllerProvider.overrideWithValue(withController ? c : null),
          themePrefsProvider.overrideWithValue(ThemePrefs(dir: Directory.systemTemp)),
        ],
        child: MaterialApp(theme: buildTheme(Palette.light), home: const Scaffold(body: SettingsPanel())),
      ));
      await _settle(tester);
      return c;
    }

    testWidgets('มีตัวควบคุม: เลือก preset สี → ตั้งค่า accent ; เลือกธีม NSL Default → select ; คืนค่าเริ่มต้นล้างทั้งหมด', (tester) async {
      final c = await pumpSettings(tester);
      expect(find.byKey(const ValueKey('nsl-preset-green')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('nsl-preset-green')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await _settle(tester);
      expect(c.appearance.presetId, 'green');

      await tester.tap(find.byKey(const ValueKey('theme-default')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await _settle(tester);
      expect(c.settings.activeThemeId, nsl.kBuiltinDefaultId);
      expect(c.effective(nsl.kBuiltinLyraPaper).id, nsl.kBuiltinDefaultId);

      await tester.ensureVisible(find.byKey(const ValueKey('theme-reset')));
      await tester.tap(find.byKey(const ValueKey('theme-reset')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await _settle(tester);
      expect(c.settings.activeThemeId, isNull);
      expect(c.appearance.isDefault, isTrue);
      expect(tester.takeException(), isNull);
      await _end(tester);
    });

    testWidgets('ธีมของผู้ใช้โผล่ในรายการ เลือกได้ ส่งออกข้อความได้ และลบได้', (tester) async {
      final c = await pumpSettings(tester);
      final src = nsl.serializeNslt(const nsl.NslThemeSpec(id: 'sea', name: 'ทะเล', core: nsl.kNslCoreVersion, extendsId: nsl.kBuiltinLyraPaperId));
      final r = (await tester.runAsync(() => c.importThemeText(src)))!;
      expect(r.ok, isTrue, reason: r.errors.join('; '));
      await _settle(tester);
      expect(find.text('ทะเล'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('theme-sea')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await _settle(tester);
      expect(c.settings.activeThemeId, 'sea');
      expect(c.exportThemeText('sea'), contains('"id"'));

      await tester.runAsync(() => c.deleteTheme('sea'));
      await _settle(tester);
      expect(find.text('ทะเล'), findsNothing);
      expect(c.settings.activeThemeId, isNull);
      await _end(tester);
    });

    testWidgets('ไม่มีตัวควบคุม (safe mode): ใช้ตัวเลือกโหมดเดิมของแอป', (tester) async {
      await pumpSettings(tester, withController: false);
      expect(find.text('กลางคืน'), findsOneWidget);
      expect(find.byKey(const ValueKey('theme-import')), findsNothing);
      await _end(tester);
    });

    testWidgets('จอแคบ 320px + ตัวอักษร 1.5× ไม่ overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpSettings(tester, size: const Size(320, 800));
      expect(tester.takeException(), isNull);
      await _end(tester);
    });
  });

  group('NslApp อ่านตัวควบคุมจาก provider', () {
    testWidgets('โหมดมืดและ accent จากตัวควบคุมมีผลสด (ไม่ต้องส่ง themes: เอง)', (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final c = nsl.NslThemeController(nsl.NslMemoryThemeStorage());
      late Directory dir;
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('lyra_pv');
        final repo = Repository(db);
        final w = await repo.createWorld('โลก');
        await seedSampleWorld(repo, w.id);
        await c.reload();
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          themePrefsProvider.overrideWithValue(ThemePrefs(dir: dir)),
          themeControllerProvider.overrideWithValue(c),
        ],
        child: const NslApp(),
      ));
      await _settle(tester);
      expect(C.isDark, isFalse);

      await tester.runAsync(() => c.setAppearance(const nsl.NslAppearance(mode: nsl.NslModeChoice.dark, presetId: 'green')));
      await _settle(tester);
      expect(C.isDark, isTrue);
      expect(C.p.accent, nsl.accentPresetById('green')!.dark.$1);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 10));
      await tester.runAsync(() async {
        await db.close();
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
    });
  });
}
