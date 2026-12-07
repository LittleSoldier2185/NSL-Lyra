import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/calendar.dart';
import '../core/event_order.dart';
import '../data/database.dart';
import '../data/repository.dart';
import '../providers.dart';
import '../theme.dart';
import 'order_conflicts.dart';

/// The world timeline: dated entries grouped by year, filterable by who/what is involved.
class TimelineView extends ConsumerWidget {
  const TimelineView({super.key, required this.onOpen});
  final void Function(Entry) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(timelineProvider).value ?? const <TimelineItem>[];
    final cal = ref.watch(calendarProvider);
    final all = ref.watch(allEntriesProvider);
    final byId = {for (final e in all) e.id: e};
    final filter = ref.watch(timelineFilterProvider);
    final world = ref.watch(activeWorldProvider);
    final order = ref.watch(eventOrderProvider);
    final constraints = ref.watch(orderConstraintsProvider);
    final datedById = {for (final i in items) i.entry.id: i};
    final conflicted = order.conflictedEntries;

    String range(Placement p) {
      final y = cal.yearLabel.isEmpty ? '' : '${cal.yearLabel} ';
      if (p.lo != null && p.hi != null) return p.lo == p.hi ? '$y${p.lo}' : '$y${p.lo}–${p.hi}';
      return p.lo != null ? 'หลัง $y${p.lo}' : 'ก่อน $y${p.hi}';
    }

    /// The conditions an entry states itself, e.g. "หลัง “สงคราม” · ก่อน “เปิดท่าเรือ”".
    String conditions(String id) => [
          for (final c in constraints)
            if (c.entryId == id && byId[c.otherId] != null) '${c.after ? 'หลัง' : 'ก่อน'} “${byId[c.otherId]!.title}”',
        ].join(' · ');

    // Events with no date of their own: placed by their conditions, in conflict, or not placeable yet.
    final mentioned = {for (final c in constraints) ...[c.entryId, c.otherId]};
    final placed = <String, double>{};
    final troubled = <Entry>[], unplaced = <Entry>[];
    for (final e in all) {
      if (datedById.containsKey(e.id)) continue;
      if (!mentioned.contains(e.id) && e.type != EntryType.event) continue;
      final p = order.placements[e.id];
      if (conflicted.contains(e.id)) {
        troubled.add(e);
      } else if (p != null && p.placed) {
        placed[e.id] = p.sortKey!;
      } else {
        unplaced.add(e);
      }
    }
    int byTitle(Entry a, Entry b) => thaiCompare(a.title, b.title);
    troubled.sort(byTitle);
    unplaced.sort(byTitle);

    // Anyone who appears in at least one event can be used as a filter.
    final involved = <String>{for (final i in items) ...i.participantIds}.where(byId.containsKey).toList()
      ..sort((a, b) => thaiCompare(byId[a]!.title, byId[b]!.title));
    // An undated event has no participants, so a filter only keeps it when it is the filtered entry.
    bool passes(String id) => filter == null || id == filter || (datedById[id]?.participantIds.contains(filter) ?? false);
    final sequence = mergeOrder(
      [for (final i in items) (i.entry.id, i.start.year)],
      placed,
      constraints,
      ignored: order.conflictedConstraints,
    ).where(passes).toList();

    _TimelineRow undatedRow(Entry e, String label) => _TimelineRow(
          key: ValueKey('relative-${e.id}'),
          entry: e,
          label: label,
          note: conditions(e.id),
          estimated: true,
          warn: conflicted.contains(e.id),
          byId: byId,
          onOpen: onOpen,
        );

    final children = <Widget>[];
    int? year;
    for (final id in sequence) {
      final item = datedById[id];
      if (item == null) {
        children.add(undatedRow(byId[id]!, 'ประมาณ ${range(order.placements[id]!)}'));
        continue;
      }
      if (item.start.year != year) {
        year = item.start.year;
        children.add(Padding(
          padding: EdgeInsets.only(top: children.isEmpty ? 0 : 18, bottom: 6),
          child: Text('${cal.yearLabel.isEmpty ? '' : '${cal.yearLabel} '}$year', style: T.serif(18, w: FontWeight.w700, color: C.accent)),
        ));
      }
      children.add(_TimelineRow(
        key: ValueKey('dated-$id'),
        entry: item.entry,
        label: cal.formatSpan(item.start, item.end),
        participantIds: item.participantIds,
        warn: conflicted.contains(id),
        byId: byId,
        onOpen: onOpen,
      ));
    }
    final troubledShown = [for (final e in troubled) if (passes(e.id)) e];
    final unplacedShown = [for (final e in unplaced) if (passes(e.id)) e];
    final nothing = children.isEmpty && troubledShown.isEmpty && unplacedShown.isEmpty;

    List<Widget> section(String title, List<Widget> rows) => [
          const SizedBox(height: 26),
          Text(title, style: T.serif(16, w: FontWeight.w700, color: C.accent)),
          const SizedBox(height: 8),
          ...rows,
        ];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('ไทม์ไลน์', style: T.serif(32, w: FontWeight.w700))),
        if (world != null)
          TextButton(onPressed: () => showCalendarDialog(context, ref), child: Text('ตั้งค่าปฏิทิน', style: T.ui(13, color: C.accent))),
      ]),
      const SizedBox(height: 4),
      Text('${items.length} เหตุการณ์ที่มีวันที่', style: T.ui(14, color: C.inkSoft)),
      if (involved.isNotEmpty) ...[
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('เฉพาะที่เกี่ยวกับ', style: T.ui(13, color: C.inkSoft)),
          PopupMenuButton<Object>(
            tooltip: '',
            onSelected: (v) => ref.read(timelineFilterProvider.notifier).set(v is String && v != _all ? v : null),
            itemBuilder: (_) => [
              const PopupMenuItem<Object>(value: _all, child: Text('ทั้งหมด')),
              for (final id in involved) PopupMenuItem<Object>(value: id, child: Text(byId[id]!.title)),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: filter == null ? Colors.transparent : C.accentTint,
                border: Border.all(color: filter == null ? C.lineInput : C.accentLine),
                borderRadius: R.c(6),
              ),
              child: Text('${filter == null ? 'ทั้งหมด' : byId[filter]?.title ?? 'ทั้งหมด'} ▾',
                  style: T.ui(13, color: filter == null ? C.ink : C.accent)),
            ),
          ),
        ]),
      ],
      if (order.conflicts.isNotEmpty) ...[
        const SizedBox(height: 14),
        Container(
          key: const ValueKey('order-conflicts'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: C.accentTint, border: Border.all(color: C.accentLine), borderRadius: R.c(8)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ลำดับเหตุการณ์ขัดแย้งกัน', style: T.ui(13, w: FontWeight.w700, color: C.accent)),
            for (final c in order.conflicts)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${c.reason == OrderConflictReason.cycle ? 'วนเป็นวงกลม' : 'วันที่ไม่ตรงกับเงื่อนไข'}: ${c.entryIds.map((id) => byId[id]?.title ?? '?').join(', ')}',
                  style: T.ui(13, color: C.ink),
                ),
              ),
            const SizedBox(height: 6),
            TextButton(
              key: const ValueKey('open-conflicts'),
              onPressed: () => showOrderConflicts(context, onOpen: onOpen),
              child: Text('ดูและแก้ไข', style: T.ui(13, color: C.accent)),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 22),
      if (items.isEmpty && nothing)
        Text('ยังไม่มีเหตุการณ์บนไทม์ไลน์ — เปิดรายการ (เช่นเหตุการณ์หรือตัวละคร) กดแก้ไข แล้วเปิด “แสดงบนไทม์ไลน์” ในส่วนไทม์ไลน์',
            style: T.ui(14, color: C.inkFaint, h: 1.6))
      else if (nothing)
        Text('ไม่มีเหตุการณ์ที่เกี่ยวกับรายการนี้', style: T.ui(14, color: C.inkFaint))
      else
        ...children,
      if (troubledShown.isNotEmpty)
        ...section('ลำดับขัดกัน (ยังไม่มีวันที่)', [for (final e in troubledShown) undatedRow(e, 'ต้องแก้ลำดับ')]),
      if (unplacedShown.isNotEmpty)
        ...section('ยังไม่มีวันที่', [for (final e in unplacedShown) undatedRow(e, 'ยังประมาณเวลาไม่ได้')]),
    ]);
  }
}

const _all = '\u0000all';

class _TimelineRow extends StatefulWidget {
  const _TimelineRow({
    super.key,
    required this.entry,
    required this.label,
    required this.byId,
    required this.onOpen,
    this.note = '',
    this.participantIds = const [],
    this.estimated = false,
    this.warn = false,
  });
  final Entry entry;

  /// The date, estimated range or state shown above the title.
  final String label;

  /// The ordering conditions of an undated event.
  final String note;
  final List<String> participantIds;

  /// No date of its own: drawn with a hollow dot.
  final bool estimated;

  /// Part of an ordering conflict.
  final bool warn;
  final Map<String, Entry> byId;
  final void Function(Entry) onOpen;

  @override
  State<_TimelineRow> createState() => _TimelineRowState();
}

class _TimelineRowState extends State<_TimelineRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final byId = widget.byId, onOpen = widget.onOpen;
    final e = widget.entry;
    final color = typeMeta[e.type]!.color;
    final people = [for (final id in widget.participantIds) if (byId[id] != null) byId[id]!];
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 18,
          child: Stack(alignment: Alignment.topCenter, children: [
            Positioned.fill(child: Center(child: Container(width: 2, color: C.line))),
            Positioned(
              top: 6,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: widget.estimated ? C.bg : color,
                  border: widget.estimated ? Border.all(color: color, width: 2) : null,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: InkWell(
            key: ValueKey('event-card-${e.id}'),
            borderRadius: R.c(8),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (widget.warn) ...[
                    Icon(Icons.warning_amber_rounded, key: ValueKey('event-warn-${e.id}'), size: 18, color: C.danger),
                    const SizedBox(width: 4),
                  ],
                  Expanded(child: Text(widget.label, style: T.ui(12, color: C.inkFaint))),
                ]),
                const SizedBox(height: 2),
                Text(e.title, style: T.ui(15, w: FontWeight.w600, color: color)),
                if (widget.note.isNotEmpty) Text(widget.note, style: T.ui(12, color: C.inkSoft)),
                if (e.summary.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(e.summary, style: T.serif(13, color: C.inkSoft, h: 1.6)),
                ],
                if (_open) ...[
                  if (e.body.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(e.body.trim(), maxLines: 12, overflow: TextOverflow.ellipsis, style: T.serif(13, color: C.ink, h: 1.7)),
                  ],
                  const SizedBox(height: 6),
                  TextButton(
                    key: ValueKey('event-open-${e.id}'),
                    onPressed: () => onOpen(e),
                    child: Text('เปิดรายการ', style: T.ui(13, color: C.accent)),
                  ),
                ],
                if (people.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    for (final p in people)
                      GestureDetector(
                        onTap: () => onOpen(p),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: C.bgChip, borderRadius: R.c(4)),
                          child: Text(p.title, style: T.ui(12, color: C.inkSoft)),
                        ),
                      ),
                  ]),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Edit the world's calendar naming: the word before the year, and month names.
Future<void> showCalendarDialog(BuildContext context, WidgetRef ref) async {
  final world = ref.read(activeWorldProvider);
  if (world == null) return;
  final cfg = ref.read(calendarProvider);
  final label = TextEditingController(text: cfg.yearLabel);
  final months = TextEditingController(text: cfg.months.join('\n'));
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('ปฏิทินของโลก', style: T.serif(18, w: FontWeight.w700)),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: label, decoration: const InputDecoration(labelText: 'คำนำหน้าปี (เช่น ปีที่, ศ.ก.)')),
            const SizedBox(height: 14),
            TextField(
              controller: months,
              minLines: 4,
              maxLines: 12,
              decoration: const InputDecoration(labelText: 'ชื่อเดือน — บรรทัดละเดือน เรียงตามลำดับ', alignLabelWithHint: true),
            ),
            const SizedBox(height: 8),
            Text('เว้นว่างไว้ได้ จะแสดงเป็น “เดือน 1, เดือน 2…” วันที่เก่าไม่หาย — เปลี่ยนแค่ชื่อที่แสดง',
                style: T.ui(12, color: C.inkFaint, h: 1.5)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ยกเลิก')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('บันทึก')),
      ],
    ),
  );
  if (ok != true) return;
  await ref.read(repositoryProvider).setCalendar(
        world.id,
        CalendarConfig(
          yearLabel: label.text.trim(),
          months: months.text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
        ),
      );
}

/// Android page wrapper.
class MobileTimelinePage extends ConsumerWidget {
  const MobileTimelinePage({super.key, required this.onOpen});
  final void Function(Entry) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(backgroundColor: C.bg, surfaceTintColor: Colors.transparent),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          child: TimelineView(onOpen: onOpen),
        ),
      );
}
