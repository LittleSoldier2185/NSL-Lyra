// การย้าย Lyra (NSL Writer Tools) มาใช้ nsl_ui — เทียบกับ theme.dart ต้นฉบับแบบอ่านอย่างเดียว
//
// อิมพอร์ตไฟล์ของแอปจริงตรง ๆ (ไม่แก้ ไม่คัดลอกค่ามาไว้ในเทสต์) ถ้าแอปจริงเปลี่ยนสี เทสต์นี้จะล้มและบอกว่าธีมในตัวต้องอัปเดต

// ignore_for_file: avoid_relative_lib_imports
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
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

import 'package:nsl_writer_tools/data/database.dart' as origdb;
import 'support/original_theme.dart' as orig;

double _contrast(Color a, Color b) => nsl.contrastRatio(a, b);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const _fieldNames = [
  'bg', 'bgPanel', 'bgBar', 'bgChip', 'hover', 'selected', 'line', 'lineSoft', 'lineInput', //
  'ink', 'body', 'inkSoft', 'inkFaint', 'accent', 'accentDark', 'accentTint', 'accentLine',
  'saved', 'danger', 'summary', 'snippet', 'chipText', 'border', 'dash', 'edge', 'navIndicator',
];

Map<String, Color> _fields(dynamic p) => {
      'bg': p.bg, 'bgPanel': p.bgPanel, 'bgBar': p.bgBar, 'bgChip': p.bgChip, 'hover': p.hover, 'selected': p.selected,
      'line': p.line, 'lineSoft': p.lineSoft, 'lineInput': p.lineInput, 'ink': p.ink, 'body': p.body, 'inkSoft': p.inkSoft,
      'inkFaint': p.inkFaint, 'accent': p.accent, 'accentDark': p.accentDark, 'accentTint': p.accentTint,
      'accentLine': p.accentLine, 'saved': p.saved, 'danger': p.danger, 'summary': p.summary, 'snippet': p.snippet,
      'chipText': p.chipText, 'border': p.border, 'dash': p.dash, 'edge': p.edge, 'navIndicator': p.navIndicator,
    };

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  tearDown(() => C.p = Palette.light);

  group('parity กับ theme.dart ต้นฉบับ (nsl.lyra.paper)', () {
    for (final b in Brightness.values) {
      final origP = b == Brightness.light ? orig.Palette.light : orig.Palette.dark;
      final mine = b == Brightness.light ? Palette.light : Palette.dark;

      test('Palette ($b) เท่าต้นฉบับทุกช่อง + onAccent = bg', () {
        final o = _fields(origP), m = _fields(mine);
        for (final k in _fieldNames) {
          expect(m[k], o[k], reason: k);
        }
        expect(mine.brightness, origP.brightness);
        expect(mine.onAccent, origP.bg, reason: 'แอปเดิมใช้พื้นแอปเป็นสีตัวอักษรบนปุ่ม accent');
      });

      test('สีประเภท 7 แบบและป้ายสถานะ 3 แบบ ($b) เท่าต้นฉบับ', () {
        for (final t in origdb.EntryType.values) {
          expect(mine.types[EntryType.values.byName(t.name)], origP.types[t], reason: t.name);
        }
        for (final s in origdb.EntryStatus.values) {
          expect(mine.statuses[EntryStatus.values.byName(s.name)], origP.statuses[s], reason: s.name);
        }
        expect(EntryType.values.map((e) => e.name), origdb.EntryType.values.map((e) => e.name));
        expect(EntryStatus.values.map((e) => e.name), origdb.EntryStatus.values.map((e) => e.name));
      });

      test('buildTheme ($b) ได้ ThemeData ที่สำคัญเท่าต้นฉบับ', () {
        final o = orig.buildTheme(origP), m = buildTheme(mine);
        expect(m.colorScheme, o.colorScheme);
        expect(m.scaffoldBackgroundColor, o.scaffoldBackgroundColor);
        expect(m.dividerColor, o.dividerColor);
        expect(m.canvasColor, o.canvasColor);
        expect(m.dialogTheme.backgroundColor, o.dialogTheme.backgroundColor);
        expect(m.popupMenuTheme.color, o.popupMenuTheme.color);
        expect(m.bottomSheetTheme.backgroundColor, o.bottomSheetTheme.backgroundColor);
        expect(m.iconTheme.color, o.iconTheme.color);
        expect(m.snackBarTheme.backgroundColor, o.snackBarTheme.backgroundColor);
        expect(m.snackBarTheme.contentTextStyle?.color, o.snackBarTheme.contentTextStyle?.color);
        expect(m.dividerTheme.color, o.dividerTheme.color);
        Color? res(ButtonStyle? s, bool fg) => (fg ? s?.foregroundColor : s?.backgroundColor)?.resolve({});
        expect(res(m.textButtonTheme.style, true), res(o.textButtonTheme.style, true));
        expect(res(m.filledButtonTheme.style, true), res(o.filledButtonTheme.style, true));
        expect(res(m.filledButtonTheme.style, false), res(o.filledButtonTheme.style, false));
        expect(m.outlinedButtonTheme.style?.side?.resolve({}), o.outlinedButtonTheme.style?.side?.resolve({}));
        expect(m.textTheme.bodyMedium?.color, o.textTheme.bodyMedium?.color);
      });
    }

    test('buildTheme โดยไม่ส่งพาเลตต์ = สว่างเหมือนเดิม', () {
      expect(buildTheme().colorScheme, orig.buildTheme(orig.Palette.light).colorScheme);
    });
  });

  group('ธีมปกติ (nsl.default) — Lyra ใช้ได้เหมือนแอปอื่น', () {
    final normal = nsl.NslThemeSpec(id: 'plain', name: 'Plain', extendsId: nsl.kBuiltinDefaultId);

    for (final b in Brightness.values) {
      test('ได้พาเลตต์ครบ ($b): ทุกประเภท/สถานะมีสี, ตัวอักษร/ป้ายอ่านได้', () {
        final p = paletteFor(b, theme: normal);
        expect(p.types.keys.toSet(), EntryType.values.toSet());
        expect(p.statuses.keys.toSet(), EntryStatus.values.toSet());
        expect(_contrast(p.ink, p.bg), greaterThan(7));
        expect(_contrast(p.inkSoft, p.bg), greaterThan(4.5));
        expect(_contrast(p.inkFaint, p.bgPanel), greaterThan(2.5));
        expect(_contrast(p.accent, p.bg), greaterThan(3));
        for (final s in EntryStatus.values) {
          expect(_contrast(p.statuses[s]!.$2, p.statuses[s]!.$1), greaterThan(4.5), reason: '$s badge');
        }
        for (final t in EntryType.values) {
          // ป้ายประเภทวาดตัวอักษรสีพื้นแอปบนสีประเภท — ต้องแยกออกได้ชัด
          expect(_contrast(p.bg, p.types[t]!), greaterThan(3), reason: '$t glyph');
        }
        // แต่ละประเภทต้องแยกสีกันออก
        expect(p.types.values.toSet().length, EntryType.values.length);
      });
    }

    test('ธีมปกติต่างจากกระดาษอุ่นจริง (ไม่ใช่ค่าเดียวกัน)', () {
      expect(paletteFor(Brightness.light, theme: normal).bg, isNot(Palette.light.bg));
    });
  });

  group('ค่า lite (accent) ทับธีมกระดาษอุ่น', () {
    test('เปลี่ยน accent → accent/onAccent/accentTint/accentLine/accentDark ตาม ; สีกระดาษ ประเภท สถานะ ไม่เปลี่ยน', () {
      final spec = nsl.kBuiltinLyraPaper.withAppearance(const nsl.NslAppearance(presetId: 'blue'));
      for (final b in Brightness.values) {
        final base = b == Brightness.light ? Palette.light : Palette.dark;
        final p = paletteFor(b, theme: spec);
        final preset = nsl.accentPresetById('blue')!.set(b == Brightness.dark);
        expect(p.accent, preset.$1);
        expect(p.accentTint, preset.$2);
        expect(p.accentDark, isNot(base.accentDark), reason: 'accentDark ต้องคำนวณใหม่ ไม่ค้างเป็นสีส้มอิฐเดิม');
        expect(p.accentLine, isNot(base.accentLine));
        // accent กลางโทนในโหมดมืด (เช่น น้ำเงิน 3A74E0) ทำให้ตัวอักษรบนปุ่มได้ไม่เกิน ~4.4:1 ไม่ว่าจะขาวหรือเข้ม — เป็นข้อจำกัดของสี
        // ไม่ใช่ความผิดพลาด (ตัวอักษรปุ่มหนา/ใหญ่ ใช้เกณฑ์ 3:1) จึงเช็กที่ 4.3 เพื่อกันไม่ให้แย่ลงกว่านี้
        expect(_contrast(p.onAccent, p.accent), greaterThanOrEqualTo(4.3));
        // ส่วนที่ไม่เกี่ยวกับ accent คงเดิมทุกบิต
        expect(p.bg, base.bg);
        expect(p.selected, base.selected);
        expect(p.body, base.body);
        expect(p.types, base.types);
        expect(p.statuses, base.statuses);
      }
    });
  });

  group('แอปจริง NslApp กับตัวควบคุมธีม', () {
    late AppDatabase db;
    late Directory dir;

    Future<void> start(WidgetTester tester, nsl.NslThemeController? themes, {Size size = const Size(360, 760)}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('lyra_theme_app');
        final repo = Repository(db);
        final w = await repo.createWorld('หมู่เกาะเงาจันทร์');
        await seedSampleWorld(repo, w.id);
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          themePrefsProvider.overrideWithValue(ThemePrefs(dir: dir)),
        ],
        child: NslApp(themes: themes),
      ));
      await _settle(tester);
    }

    Future<void> stop(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 10));
      await tester.runAsync(() async {
        await db.close();
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
    }

    Color primary(WidgetTester t) => Theme.of(t.element(find.byType(Scaffold).first)).colorScheme.primary;

    testWidgets('ไม่ส่งตัวควบคุม = กระดาษอุ่นเดิม', (tester) async {
      await start(tester, null);
      expect(primary(tester), Palette.light.accent);
      expect(find.text('ไลรา วาเลน'), findsOneWidget);
      await stop(tester);
    });

    testWidgets('นำเข้าไฟล์ .nslt (แบบ Android) → เลือก → แอปเปลี่ยนสีสด และหน้าที่เปิดอยู่/ข้อมูลไม่หาย', (tester) async {
      final themes = nsl.NslThemeController(nsl.NslMemoryThemeStorage());
      await start(tester, themes);
      expect(primary(tester), Palette.light.accent);

      await tester.tap(find.text('ไลรา วาเลน')); // เปิดหน้ารายละเอียดไว้ก่อน
      await _settle(tester);
      expect(find.text('ไลรา วาเลน'), findsWidgets);

      final src = nsl.serializeNslt(nsl.NslThemeSpec(
        id: 'sea',
        name: 'Sea',
        core: nsl.kNslCoreVersion,
        extendsId: nsl.kBuiltinLyraPaperId,
        light: const nsl.NslModeSpec(colors: {'accent': Color(0xFF1D4ED8)}),
      ));
      final r = (await tester.runAsync(() => themes.importThemeText(src)))!;
      expect(r.ok, isTrue, reason: r.errors.join('; '));
      await tester.runAsync(() => themes.select('sea'));
      await _settle(tester);

      expect(primary(tester), const Color(0xFF1D4ED8));
      expect(C.p.accent, const Color(0xFF1D4ED8), reason: 'C ต้องตามธีมใหม่');
      expect(find.text('ไลรา วาเลน'), findsWidgets, reason: 'หน้าที่เปิดอยู่ต้องไม่หาย');
      expect(tester.takeException(), isNull);
      await stop(tester);
    });

    testWidgets('ค่า lite เปลี่ยนสด ; ล้างแล้วกลับ ; safe mode ใช้ธีมในตัว', (tester) async {
      final themes = nsl.NslThemeController(nsl.NslMemoryThemeStorage());
      await start(tester, themes);
      final green = nsl.accentPresetById('green')!.light.$1;

      await tester.runAsync(() => themes.setAppearance(const nsl.NslAppearance(presetId: 'green')));
      await _settle(tester);
      expect(primary(tester), green);

      await tester.runAsync(() => themes.setSafeMode(true));
      await _settle(tester);
      expect(primary(tester), Palette.light.accent, reason: 'safe mode ต้องล้างทุกอย่างที่ผู้ใช้ปรับ');

      await tester.runAsync(() => themes.setSafeMode(false));
      await _settle(tester);
      expect(primary(tester), green);

      await tester.runAsync(() => themes.setAppearance(themes.appearance.clearedAccent()));
      await _settle(tester);
      expect(primary(tester), Palette.light.accent);
      await stop(tester);
    });

    testWidgets('ธีมที่ใช้ไม่ได้ (ฐานหาย) → ถอยไปกระดาษอุ่น ไม่ล้ม', (tester) async {
      final storage = nsl.NslMemoryThemeStorage();
      final themes = nsl.NslThemeController(storage);
      await start(tester, themes);
      await tester.runAsync(() async {
        await storage.saveTheme(const nsl.NslThemeSpec(id: 'broken', name: 'B', extendsId: 'user.gone'));
        await themes.reload();
        await themes.select('broken');
      });
      await _settle(tester);
      expect(primary(tester), Palette.light.accent);
      expect(tester.takeException(), isNull);
      await stop(tester);
    });

    testWidgets('โหมดมืดยังใช้ได้กับธีมจากไฟล์ (ธีมปกติ nsl.default) บนจอ PC และไม่ overflow', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final storage = nsl.NslMemoryThemeStorage();
      final themes = nsl.NslThemeController(storage);
      await start(tester, themes, size: const Size(1280, 820));
      await tester.runAsync(() async {
        await storage.saveTheme(const nsl.NslThemeSpec(id: 'plain', name: 'Plain', extendsId: nsl.kBuiltinDefaultId));
        await themes.reload();
        await themes.select('plain');
      });
      await _settle(tester);
      final expected = paletteFor(Brightness.dark, theme: const nsl.NslThemeSpec(id: 'plain', name: 'Plain', extendsId: nsl.kBuiltinDefaultId));
      expect(C.isDark, isTrue);
      expect(Theme.of(tester.element(find.byType(Scaffold).first)).scaffoldBackgroundColor, expected.bg);
      expect(tester.takeException(), isNull);
      await stop(tester);
    });
  });
}
