import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/event_order.dart';
import '../data/database.dart';
import '../data/repository.dart';
import '../providers.dart';
import '../theme.dart';

/// Opens the list of ordering conflicts: full screen on a phone, a dialog on a wide window.
Future<void> showOrderConflicts(BuildContext context, {required void Function(Entry) onOpen}) async {
  final narrow = MediaQuery.sizeOf(context).width < 700;
  final picked = await showDialog<Entry>(
    context: context,
    builder: (_) => narrow
        ? const Dialog.fullscreen(child: OrderConflictsView())
        : const Dialog(child: SizedBox(width: 560, height: 560, child: OrderConflictsView())),
  );
  if (picked != null) onOpen(picked);
}

/// Every conflict with the conditions that cause it. Nothing is removed unless the writer asks.
/// Closes with the entry to open, if one was chosen.
class OrderConflictsView extends ConsumerWidget {
  const OrderConflictsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(eventOrderProvider);
    final constraints = {for (final c in ref.watch(orderConstraintsProvider)) c.id: c};
    final byId = {for (final e in ref.watch(allEntriesProvider)) e.id: e};
    final cal = ref.watch(calendarProvider);
    final dates = {for (final t in ref.watch(timelineProvider).value ?? const <TimelineItem>[]) t.entry.id: cal.formatSpan(t.start, t.end)};

    String name(String id) => '“${byId[id]?.title ?? '?'}”${dates[id] == null ? '' : ' (${dates[id]})'}';
    String sentence(OrderConstraint c) {
      final gaps = [
        if (c.minGap != null) 'อย่างน้อย ${c.minGap} ปี',
        if (c.maxGap != null) 'อย่างมาก ${c.maxGap} ปี',
      ].join(' ');
      return '${name(c.entryId)} ต้องเกิด${c.after ? 'หลัง' : 'ก่อน'} ${name(c.otherId)}${gaps.isEmpty ? '' : ' · ห่าง$gaps'}';
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('ลำดับขัดกัน', style: T.serif(20, w: FontWeight.w700))),
          IconButton(tooltip: 'ปิด', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        ]),
        Expanded(
          child: ListView(children: [
            if (order.conflicts.isEmpty)
              Text('ไม่มีลำดับที่ขัดกันแล้ว', style: T.ui(14, color: C.inkSoft))
            else
              Text('ยังไม่มีอะไรถูกลบ — เอาเงื่อนไขที่ผิดออก หรือเปิดรายการเพื่อแก้วันที่', style: T.ui(13, color: C.inkSoft, h: 1.6)),
            for (final conflict in order.conflicts) ...[
              const SizedBox(height: 16),
              Text(
                conflict.reason == OrderConflictReason.cycle ? 'เงื่อนไขวนเป็นวงกลม' : 'วันที่ไม่ตรงกับเงื่อนไข',
                style: T.ui(14, w: FontWeight.w700, color: C.danger),
              ),
              for (final c in [for (final id in conflict.constraintIds) if (constraints[id] != null) constraints[id]!])
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(border: Border.all(color: C.line), borderRadius: R.c(10)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sentence(c), style: T.ui(14, h: 1.6)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 6, children: [
                      OutlinedButton(
                        key: ValueKey('remove-constraint-${c.id}'),
                        onPressed: () => ref.read(repositoryProvider).deleteConstraint(c.id),
                        child: Text('เอาเงื่อนไขนี้ออก', style: T.ui(13)),
                      ),
                      for (final id in {c.entryId, c.otherId})
                        if (byId[id] != null)
                          TextButton(
                            onPressed: () => Navigator.pop(context, byId[id]),
                            child: Text('เปิด ${byId[id]!.title}', style: T.ui(13, color: C.accent)),
                          ),
                    ]),
                  ]),
                ),
            ],
          ]),
        ),
      ]),
    );
  }
}
