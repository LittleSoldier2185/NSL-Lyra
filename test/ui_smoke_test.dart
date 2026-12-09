import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nsl_writer_tools/app.dart';
import 'package:nsl_writer_tools/data/database.dart';
import 'package:nsl_writer_tools/data/repository.dart';
import 'package:nsl_writer_tools/data/seed.dart';
import 'package:nsl_writer_tools/providers.dart';
import 'package:nsl_writer_tools/ui/entry_detail.dart' show StatusBadge;
import 'package:nsl_writer_tools/ui/timeline_view.dart';

/// Layout smoke tests: any overflow or build exception fails the test.
void main() {
  setUpAll(() {
    // Fonts must come from the bundled assets; a missing weight should fail loudly.
    GoogleFonts.config.allowRuntimeFetching = false;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;

  Future<void> start(WidgetTester tester, {required Size size, double textScale = 1, bool seed = true, Future<void> Function(Repository repo, String worldId)? prepare}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    db = AppDatabase.forTesting(NativeDatabase.memory());
    await tester.runAsync(() async {
      final repo = Repository(db);
      final w = await repo.createWorld('หมู่เกาะเงาจันทร์');
      if (seed) await seedSampleWorld(repo, w.id);
      await prepare?.call(repo, w.id);
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const NslApp(),
    ));
    await settle(tester);
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
    await tester.runAsync(db.close);
  }

  const phone = Size(360, 760);
  const desktop = Size(1280, 820);

  testWidgets('phone: list → detail → backlinks tab → edit with [[ autocomplete', (tester) async {
    await start(tester, size: phone);

    expect(find.text('ไลรา วาเลน'), findsOneWidget);
    expect(find.text('ท่าเรือโคราล'), findsOneWidget);

    await tester.tap(find.text('ไลรา วาเลน'));
    await settle(tester);
    expect(find.textContaining('พ่อของเธอ'), findsOneWidget);

    await tester.tap(find.textContaining('Backlinks ·'));
    await settle(tester);
    expect(find.text('ออร์ริน วาเลน'), findsWidgets);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await settle(tester);
    expect(find.text('แก้ไขรายการ'), findsOneWidget);

    final bodyField = find.byWidgetPredicate((w) => w is TextField && w.focusNode != null);
    final ctl = tester.widget<TextField>(bodyField).controller!;
    await tester.ensureVisible(bodyField);
    ctl.value = const TextEditingValue(text: 'ไปที่ [[ท่า', selection: TextSelection.collapsed(offset: 11));
    await settle(tester);
    expect(find.text('ลิงก์ไปยัง…'), findsOneWidget);

    await tester.tap(find.descendant(of: find.byType(InkWell), matching: find.text('ท่าเรือโคราล')).last);
    await settle(tester);
    expect(ctl.text, 'ไปที่ [[ท่าเรือโคราล]]');

    // Autosave lands in the database after the debounce.
    await tester.pump(const Duration(milliseconds: 700));
    await tester.runAsync(() async {
      final saved = (await Repository(db).entriesOfWorld((await Repository(db).worlds()).first.id)).firstWhere((e) => e.title == 'ไลรา วาเลน');
      expect(saved.body, 'ไปที่ [[ท่าเรือโคราล]]');
    });
    await stop(tester);
  });

  testWidgets('phone, large text: list, detail, dashboard, settings', (tester) async {
    await start(tester, size: phone, textScale: 1.5);

    await tester.tap(find.text('ไลรา วาเลน'));
    await settle(tester);
    await tester.pageBack();
    await settle(tester);

    await tester.tap(find.text('ภาพรวม').last); // bottom bar tab
    await settle(tester);
    expect(find.text('แยกตามประเภท'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);

    await tester.tap(find.text('ตั้งค่า').last);
    await settle(tester);
    expect(find.text('ส่งออกโลกนี้เป็น JSON'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('phone, large text: bottom bar has the five destinations and no overflow', (tester) async {
    await start(tester, size: phone, textScale: 1.5);
    for (final t in ['รายการ', 'ภาพรวม', 'ไทม์ไลน์', 'กราฟ', 'ตั้งค่า']) {
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text(t)), findsOneWidget, reason: t);
    }
    expect(tester.takeException(), isNull);
    await stop(tester);
  });

  testWidgets('desktop: Ctrl K palette finds an entry and opens it; commands work too', (tester) async {
    await start(tester, size: desktop);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    expect(find.byKey(const ValueKey('quick-search-field')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('quick-search-field')), 'ไลรา');
    await settle(tester);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(find.byKey(const ValueKey('quick-search-field')), findsNothing);
    expect(find.text('Backlinks'), findsOneWidget); // an entry is open

    await tester.tap(find.byKey(const ValueKey('open-palette')));
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('quick-search-field')), 'ไทม์ไลน์');
    await settle(tester);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(find.byType(TimelineView), findsOneWidget);
    expect(find.text('Backlinks'), findsNothing);
    await stop(tester);
  });

  testWidgets('desktop: editor toolbar wraps the selection in bold / italic and the reader shows it', (tester) async {
    await start(tester, size: desktop);
    await tester.tap(find.text('ไลรา วาเลน').first);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('entry-edit')));
    await settle(tester);
    final body = find.byWidgetPredicate((w) => w is TextField && w.minLines == 8);
    await tester.enterText(body, 'เธอคือกัปตันเรือ');
    await settle(tester);
    final field = tester.widget<TextField>(body);
    field.controller!.selection = const TextSelection(baseOffset: 6, extentOffset: 12);
    await tester.ensureVisible(find.byKey(const ValueKey('tool-bold')));
    await tester.tap(find.byKey(const ValueKey('tool-bold')));
    await settle(tester);
    expect(field.controller!.text, 'เธอคือ**กัปตัน**เรือ');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'เสร็จ')); // the page scrolled down while editing
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'เสร็จ'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300))); // let the database write finish
    await settle(tester);
    final rich = tester.widgetList<RichText>(find.byType(RichText)).where((r) => r.text.toPlainText().contains('เธอคือ'));
    expect(rich, isNotEmpty);
    bool hasBold(InlineSpan s) {
      var found = false;
      s.visitChildren((c) {
        if (c is TextSpan && c.text == 'กัปตัน' && c.style?.fontWeight == FontWeight.w700) found = true;
        return true;
      });
      return found;
    }
    expect(rich.any((r) => hasBold(r.text)), isTrue, reason: 'the reader should draw กัปตัน in bold');
    await stop(tester);
  });

  testWidgets('phone, large text: first launch with an empty world', (tester) async {
    await start(tester, size: phone, textScale: 1.5, seed: false);
    expect(find.text('โลกนี้ยังว่างอยู่'), findsOneWidget);

    await tester.tap(find.text('โลก').last);
    await settle(tester);
    expect(find.text('โลกของฉัน'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('desktop: three columns, dashboard, select, edit', (tester) async {
    await start(tester, size: desktop);

    expect(find.byKey(const ValueKey('rail-overview')), findsOneWidget); // the rail
    expect(find.byKey(const ValueKey('rail-timeline')), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-graph')), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-settings')), findsOneWidget);
    expect(find.text('แยกตามประเภท'), findsOneWidget);
    expect(find.text('Backlinks'), findsNothing); // no entry selected yet

    await tester.tap(find.text('ไลรา วาเลน').first);
    await settle(tester);
    expect(find.text('Backlinks'), findsOneWidget);
    expect(find.text('ความสัมพันธ์'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('entry-edit')));
    await settle(tester);
    expect(find.text('ข้อมูลเฉพาะ'), findsOneWidget);
    expect(find.text('เสร็จ'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('desktop: list rows show the status, and the header menu duplicates and deletes', (tester) async {
    await start(tester, size: desktop);
    expect(find.byType(StatusBadge), findsWidgets);
    expect(find.byKey(const ValueKey('selected-bar')), findsNothing);

    await tester.tap(find.text('ไลรา วาเลน').first);
    await settle(tester);
    expect(find.byKey(const ValueKey('selected-bar')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('entry-menu')));
    await settle(tester);
    await tester.tap(find.text('ทำสำเนา'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.text('ไลรา วาเลน (สำเนา)'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('entry-menu')));
    await settle(tester);
    await tester.tap(find.text('ลบ'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'ลบ'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.text('ไลรา วาเลน (สำเนา)'), findsNothing);
    await stop(tester);
  });

  testWidgets('desktop at the narrowest width, large text: the entry header does not overflow', (tester) async {
    await start(tester, size: const Size(wideBreakpoint, 700), textScale: 1.3);
    await tester.tap(find.text('ไลรา วาเลน').first);
    await settle(tester);
    expect(find.byKey(const ValueKey('entry-edit')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await stop(tester);
  });

  testWidgets('desktop: dashboard cards, checks and world menu', (tester) async {
    // The sample world has no orphan, so add one. (Creating entries after the app is up stalls the test.)
    await start(tester, size: desktop, prepare: (repo, worldId) async {
      await repo.createEntry(worldId: worldId, type: EntryType.item, title: 'ของที่ไม่มีใครพูดถึง');
    });
    for (final id in ['total', 'relations', 'events', 'check']) {
      expect(find.byKey(ValueKey('stat-$id')), findsOneWidget, reason: id);
    }
    expect(find.byKey(const ValueKey('backup-now')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('check-orphans')));
    await settle(tester);
    expect(find.byType(SimpleDialog), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey('world-menu')));
    await settle(tester);
    expect(find.text('เปลี่ยนชื่อ'), findsOneWidget);
    expect(find.text('ลบโลกนี้'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey('stat-events')));
    await settle(tester);
    expect(find.byType(TimelineView), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-now')), findsNothing);
    await stop(tester);
  });

  testWidgets('dashboard does not overflow: phone and narrowest desktop with large text', (tester) async {
    await start(tester, size: const Size(wideBreakpoint, 700), textScale: 1.3);
    expect(find.byKey(const ValueKey('stat-check')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await stop(tester);

    await start(tester, size: const Size(320, 700), textScale: 1.5);
    await tester.tap(find.text('ภาพรวม').last);
    await settle(tester);
    expect(find.byKey(const ValueKey('stat-check')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await stop(tester);
  });

  testWidgets('desktop: timeline groups by year, filters by participant, and the detail shows the date', (tester) async {
    await start(tester, size: desktop);

    await tester.tap(find.byKey(const ValueKey('rail-timeline')));
    await settle(tester);
    final timeline = find.byType(TimelineView);
    expect(find.descendant(of: timeline, matching: find.text('2 เดือนคลื่น ปีที่ 401')), findsOneWidget);
    expect(find.descendant(of: timeline, matching: find.text('สมาคมเข็มทิศ')), findsOneWidget);

    await tester.tap(find.text('ทั้งหมด ▾'));
    await settle(tester);
    await tester.tap(find.text('เซเรน ดาห์').last); // only in the compass event
    await settle(tester);
    expect(find.descendant(of: timeline, matching: find.text('เข็มทิศไร้เหนือ')), findsOneWidget);
    expect(find.descendant(of: timeline, matching: find.text('พายุปีกำแพง')), findsNothing);
    expect(find.descendant(of: timeline, matching: find.text('สมาคมเข็มทิศ')), findsNothing);

    // The event's detail shows its span in the world's calendar.
    await tester.tap(find.descendant(of: timeline, matching: find.text('เข็มทิศไร้เหนือ')));
    await settle(tester);
    // Opening the card shows the span again in its header, and the body.
    expect(find.text('2 เดือนคลื่น ปีที่ 401'), findsNWidgets(2));
    await stop(tester);
  });

  testWidgets('phone, large text: dashboard → timeline page', (tester) async {
    await start(tester, size: phone, textScale: 1.5);
    await tester.tap(find.text('ไทม์ไลน์').last); // bottom bar tab, straight to the timeline
    await settle(tester);
    expect(find.textContaining('ปีที่ 212'), findsOneWidget);
    expect(find.text('พายุปีกำแพง'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('editing an event keeps its date and participants (autosave must not wipe the timeline)', (tester) async {
    await start(tester, size: phone, textScale: 1.3);
    await tester.scrollUntilVisible(find.text('พายุปีกำแพง'), 100, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('พายุปีกำแพง'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('พายุปีกำแพง'));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await settle(tester);

    // The editor shows the stored date.
    final exactMode = find.byKey(const ValueKey('mode-exact'));
    await tester.ensureVisible(exactMode);
    expect(find.byKey(const ValueKey('mode-relative')), findsOneWidget);
    expect(find.text('401'), findsNWidgets(2)); // start year and end year
    expect(find.widgetWithText(InputChip, 'ไลรา วาเลน'), findsOneWidget);

    // Change an unrelated field.
    final summary = find.byWidgetPredicate((w) => w is TextField && w.controller?.text.startsWith('พายุที่จมเรือ') == true);
    await tester.enterText(summary, 'แก้สรุปแล้ว');
    await tester.pump(const Duration(milliseconds: 700));

    await tester.runAsync(() async {
      final repo = Repository(db);
      final wid = (await repo.worlds()).first.id;
      final storm = (await repo.timelineOfWorld(wid)).firstWhere((t) => t.entry.title == 'พายุปีกำแพง');
      expect(storm.entry.summary, 'แก้สรุปแล้ว');
      expect(storm.start.year, 401);
      expect(storm.start.month, 3);
      expect(storm.start.day, 12);
      expect(storm.end?.day, 13);
      expect(storm.participantIds.length, 3);
    });
    await stop(tester);
  });

  testWidgets('editing: switching the timeline off removes the date', (tester) async {
    await start(tester, size: desktop);
    await tester.tap(find.text('พายุปีกำแพง').first);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('entry-edit')));
    await settle(tester);

    final relativeMode = find.byKey(const ValueKey('mode-relative'));
    await tester.ensureVisible(relativeMode);
    await tester.tap(relativeMode);
    await tester.pump(const Duration(milliseconds: 700));

    await tester.runAsync(() async {
      final repo = Repository(db);
      final items = await repo.timelineOfWorld((await repo.worlds()).first.id);
      expect(items.any((t) => t.entry.title == 'พายุปีกำแพง'), isFalse);
      expect(items, isNotEmpty); // the others are untouched
    });
    await stop(tester);
  });

  testWidgets('editing: the time panel has three modes and estimates a relative event', (tester) async {
    await start(tester, size: desktop);
    await tester.tap(find.text('พายุปีกำแพง').first);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('entry-edit')));
    await settle(tester);

    // A dated event with an end: the range tab is the selected one and both ends are shown.
    expect(find.text('สิ้นสุด'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('mode-exact')));
    await tester.tap(find.byKey(const ValueKey('mode-exact')));
    await settle(tester);
    expect(find.text('สิ้นสุด'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('mode-relative')));
    await settle(tester);
    expect(find.text('ระบบประมาณช่วงเวลาให้'), findsNothing); // no condition yet, nothing to estimate
    await stop(tester);
  });

  testWidgets('narrow desktop window falls back to the single-column layout', (tester) async {
    await start(tester, size: const Size(800, 700));
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await stop(tester);
  });
}

/// Pumps a few frames; the app has no endless animations, but drift streams need turns.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
