import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nsl_writer_tools/core/calendar.dart';
import 'package:nsl_writer_tools/data/database.dart';
import 'package:nsl_writer_tools/data/repository.dart';
import 'package:nsl_writer_tools/providers.dart';
import 'package:nsl_writer_tools/ui/order_conflicts.dart';
import 'package:nsl_writer_tools/ui/timeline_view.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
    await tester.runAsync(db.close);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> show(WidgetTester tester,
      {required bool conflict, bool loose = false, Size size = const Size(900, 1400), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await tester.runAsync(() async {
      final repo = Repository(db);
      final w = await repo.createWorld('w');
      final war = await repo.createEntry(worldId: w.id, type: EntryType.event, title: 'สงคราม');
      final take = await repo.createEntry(worldId: w.id, type: EntryType.event, title: 'ยึดเมือง');
      await repo.setTimeline(war.id, start: const WorldDate(312));
      await repo.setOrdering(take.id, [OrderInput(otherId: war.id, after: true, minGap: 2, maxGap: 10)]);
      if (loose) await repo.createEntry(worldId: w.id, type: EntryType.event, title: 'ซ่อนเข็มทิศ');
      if (conflict) {
        await repo.setTimeline(take.id, start: const WorldDate(300));
      }
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(body: SingleChildScrollView(child: TimelineView(onOpen: (_) {}))),
      ),
    ));
    await settle(tester);
  }

  testWidgets('an undated event ordered after a dated one shows its estimated range', (tester) async {
    await show(tester, conflict: false);
    expect(find.textContaining('ประมาณ'), findsOneWidget);
    expect(find.textContaining('314–322'), findsOneWidget);
    expect(find.byKey(const ValueKey('order-conflicts')), findsNothing);
    await close(tester);
  });

  testWidgets('tapping a dated card expands it instead of leaving the page', (tester) async {
    await show(tester, conflict: true);
    expect(find.text('เปิดรายการ'), findsNothing);
    await tester.tap(find.byWidgetPredicate((w) => w is InkWell && w.key.toString().contains('event-card-')).first);
    await tester.pump();
    expect(find.text('เปิดรายการ'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the conflict screen removes a condition only when asked', (tester) async {
    await show(tester, conflict: true);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('open-conflicts')));
    await tester.pumpAndSettle();
    expect(find.textContaining('ต้องเกิดหลัง'), findsOneWidget);
    await tester.tap(find.text('เอาเงื่อนไขนี้ออก'));
    await settle(tester);
    expect(find.text('ไม่มีลำดับที่ขัดกันแล้ว'), findsOneWidget);
    await close(tester);
  });

  testWidgets('events that cannot be placed are listed, not hidden', (tester) async {
    await show(tester, conflict: false, loose: true);
    expect(find.text('ยังไม่มีวันที่'), findsOneWidget);
    expect(find.text('ซ่อนเข็มทิศ'), findsOneWidget);
    await close(tester);
  });

  testWidgets('narrow phone with large text: timeline and conflict screen do not overflow', (tester) async {
    await show(tester, conflict: true, loose: true, size: const Size(320, 700), textScale: 1.5);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('open-conflicts')));
    await tester.tap(find.byKey(const ValueKey('open-conflicts')));
    await tester.pumpAndSettle();
    expect(find.byType(OrderConflictsView), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('dates that contradict a condition raise the conflict banner', (tester) async {
    await show(tester, conflict: true);
    expect(find.byKey(const ValueKey('order-conflicts')), findsOneWidget);
    await close(tester);
  });
}
