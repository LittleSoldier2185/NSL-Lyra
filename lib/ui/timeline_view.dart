import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/calendar.dart';
import '../core/event_order.dart';
import '../data/database.dart';
import '../data/repository.dart';
import '../providers.dart';
import '../theme.dart';
import 'entry_detail.dart' show StatusBadge;
import 'entry_list.dart' show TypeGlyph;
import 'order_conflicts.dart';

/// The world timeline: dated entries grouped by year, filterable by who/what is involved.
class TimelineView extends ConsumerWidget {
  const TimelineView({super.key, required this.onOpen, this.compact = false});
  final void Function(Entry) onOpen;

  /// On the phone the page's app bar already carries the title.
  final bool compact;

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
    final dateWidth = MediaQuery.sizeOf(context).width < 600 ? 84.0 : 132.0;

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
          dateWidth: dateWidth,
          sub: '',
          label: label,
          note: conditions(e.id),
          estimated: true,
          warn: conflicted.contains(e.id),
          byId: byId,
          onOpen: onOpen,
        );

    final children = <Widget>[];
    for (final id in sequence) {
      final item = datedById[id];
      if (item == null) {
        children.add(undatedRow(byId[id]!, '≈ ${range(order.placements[id]!)}'));
        continue;
      }
      children.add(_TimelineRow(
        key: ValueKey('dated-$id'),
        entry: item.entry,
        dateWidth: dateWidth,
        sub: 'วันที่แน่นอน',
        label: cal.formatSpan(item.start, item.end),
        participantIds: item.participantIds,
        warn: conflicted.contains(id),
        byId: byId,
        onOpen: onOpen,
      ));
    }
    if (children.isNotEmpty && children.last is _TimelineRow) {
      children[children.length - 1] = (children.last as _TimelineRow).asLast();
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
        Expanded(child: compact ? const SizedBox.shrink() : Text('ไทม์ไลน์', style: T.serif(32, w: FontWeight.w700))),
        if (world != null)
          TextButton(onPressed: () => showCalendarDialog(context, ref), child: Text('ตั้งค่าปฏิทิน', style: T.ui(13, color: C.accent))),
      ]),
      const SizedBox(height: 4),
      Text('${world?.name ?? ''} · ${items.length} เหตุการณ์ที่มีวันที่', style: T.ui(14, color: C.inkSoft)),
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
    required this.sub,
    required this.byId,
    required this.onOpen,
    required this.dateWidth,
    this.note = '',
    this.participantIds = const [],
    this.estimated = false,
    this.warn = false,
    this.last = false,
  });
  final Entry entry;

  /// The date or estimated range, shown in the left column.
  final String label;

  /// Small text under [label], e.g. "วันที่แน่นอน".
  final String sub;

  /// The ordering conditions of an undated event.
  final String note;
  final List<String> participantIds;

  /// No date of its own: drawn with a hollow dot and a dashed line.
  final bool estimated;

  /// Part of an ordering conflict.
  final bool warn;
  final bool last;
  final double dateWidth;
  final Map<String, Entry> byId;
  final void Function(Entry) onOpen;

  /// Same row without the line running on below it.
  _TimelineRow asLast() => _TimelineRow(
        key: key,
        entry: entry,
        label: label,
        sub: sub,
        byId: byId,
        onOpen: onOpen,
        dateWidth: dateWidth,
        note: note,
        participantIds: participantIds,
        estimated: estimated,
        warn: warn,
        last: true,
      );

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
    final marked = _open || widget.warn;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: widget.dateWidth,
          child: Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(widget.label,
                  textAlign: TextAlign.right,
                  style: T.ui(widget.estimated ? 13 : 14, w: FontWeight.w700, color: widget.estimated ? C.inkSoft : C.ink)),
              if (widget.sub.isNotEmpty) Text(widget.sub, textAlign: TextAlign.right, style: T.ui(12, color: C.inkSoft)),
            ]),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 14,
          child: Stack(children: [
            if (!widget.last)
              Positioned(
                left: 6,
                top: 20,
                bottom: -4,
                width: 2,
                child: widget.estimated ? CustomPaint(painter: _DashedLine(C.lineInput)) : ColoredBox(color: C.line),
              ),
            Positioned(
              top: 6,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: widget.estimated ? C.bg : color,
                  shape: BoxShape.circle,
                  border: widget.estimated ? Border.all(color: color, width: 2) : Border.all(color: C.bg, width: 2),
                  boxShadow: widget.estimated ? null : [BoxShadow(color: color, spreadRadius: 1)],
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Material(
              color: C.bg,
              shape: RoundedRectangleBorder(
                borderRadius: R.c(_open ? 14 : 12),
                side: BorderSide(color: marked ? C.accent : C.line, width: marked ? 2 : 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('event-card-${e.id}'),
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: _open ? 16 : 14, vertical: _open ? 14 : 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      TypeGlyph(e.type, size: _open ? 38 : 34),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            if (widget.warn) ...[
                              Icon(Icons.warning_amber_rounded, key: ValueKey('event-warn-${e.id}'), size: 18, color: C.danger),
                              const SizedBox(width: 4),
                            ],
                            Expanded(child: Text(e.title, style: T.ui(_open ? 18 : 14, w: _open ? FontWeight.w700 : FontWeight.w600))),
                          ]),
                          if (_open)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Row(children: [
                                StatusBadge(e.status),
                                const SizedBox(width: 8),
                                Flexible(child: Text(widget.label, style: T.ui(12, color: C.inkSoft))),
                              ]),
                            )
                          else if (e.summary.isNotEmpty)
                            Text(e.summary, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.ui(12, color: C.inkSoft)),
                        ]),
                      ),
                      Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20, color: C.inkFaint),
                    ]),
                    if (widget.note.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: C.accentTint, borderRadius: R.c(6)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.swap_vert, size: 14, color: C.accent),
                          const SizedBox(width: 6),
                          Flexible(child: Text(widget.note, style: T.ui(12, color: C.accent))),
                        ]),
                      ),
                    ],
                    if (_open) ...[
                      if (e.body.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(e.body.trim(), maxLines: 12, overflow: TextOverflow.ellipsis, style: T.serif(15, color: C.ink, h: 1.9)),
                      ],
                      if (people.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, runSpacing: 6, children: [
                          for (final p in people)
                            InkWell(
                              borderRadius: R.c(8),
                              onTap: () => onOpen(p),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                                decoration: BoxDecoration(color: C.bgChip, borderRadius: R.c(8)),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  TypeGlyph(p.type, size: 20),
                                  const SizedBox(width: 6),
                                  Text(p.title, style: T.ui(12, w: FontWeight.w500)),
                                ]),
                              ),
                            ),
                        ]),
                      ],
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          key: ValueKey('event-open-${e.id}'),
                          onPressed: () => onOpen(e),
                          child: Text('เปิดรายการ', style: T.ui(13, w: FontWeight.w600, color: C.accent)),
                        ),
                      ),
                    ] else if (people.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(people.map((p) => p.title).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.ui(12, color: C.inkFaint)),
                    ],
                  ]),
                ),
              ),
            ),
          ),
          ]),
        ),
      ]),
    );
  }
}

class _DashedLine extends CustomPainter {
  _DashedLine(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (double y = 0; y < size.height; y += 10) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 5), p);
    }
  }

  @override
  bool shouldRepaint(_DashedLine old) => old.color != color;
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
        appBar: AppBar(
          backgroundColor: C.bg,
          surfaceTintColor: Colors.transparent,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ไทม์ไลน์', style: T.ui(19, w: FontWeight.w700)),
            Text(ref.watch(activeWorldProvider)?.name ?? '', style: T.ui(12, color: C.inkSoft)),
          ]),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          child: TimelineView(onOpen: onOpen, compact: true),
        ),
      );
}
