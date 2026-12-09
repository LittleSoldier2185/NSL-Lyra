import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/stats.dart';
import '../data/database.dart';
import '../data/repository.dart';
import '../providers.dart';
import '../theme.dart';
import 'actions.dart';
import 'entry_detail.dart' show StatusBadge;
import 'entry_list.dart';

final statsProvider = Provider<WorldStats>((ref) => computeStats(ref.watch(allEntriesProvider)));

/// Overview of the active world: headline numbers, what needs checking, recent edits,
/// plus world management (switch / new / rename / delete).
class WorldDashboard extends ConsumerWidget {
  const WorldDashboard({super.key, required this.onOpen, this.onNewEntry, this.onOpenTimeline, this.onOpenGraph});
  final void Function(Entry) onOpen;
  final VoidCallback? onNewEntry;
  final VoidCallback? onOpenTimeline;
  final VoidCallback? onOpenGraph;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final world = ref.watch(activeWorldProvider);
    final stats = ref.watch(statsProvider);
    if (world == null) return const SizedBox.shrink();

    final header = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 16,
      runSpacing: 12,
      children: [
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('โลกที่เปิดอยู่', style: T.ui(12, w: FontWeight.w600, color: C.inkFaint)),
          Text(world.name, style: T.serif(34, w: FontWeight.w700, h: 1.4)),
        ]),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OutlinedButton.icon(
            onPressed: () => showWorldDialog(context, ref),
            icon: const Icon(Icons.public, size: 18),
            label: Text('เปลี่ยนโลก', style: T.ui(13, w: FontWeight.w500)),
          ),
          FilledButton.icon(
            onPressed: () => createWorldFlow(context, ref),
            icon: const Icon(Icons.add, size: 18),
            label: Text('สร้างโลกใหม่', style: T.ui(13, w: FontWeight.w500, color: C.bg)),
          ),
          PopupMenuButton<String>(
            key: const ValueKey('world-menu'),
            tooltip: 'จัดการโลกนี้',
            icon: const Icon(Icons.more_horiz),
            onSelected: (v) => v == 'rename' ? renameWorldFlow(context, ref, world) : deleteWorldFlow(context, ref, world),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'rename', child: Text('เปลี่ยนชื่อ', style: T.ui(13))),
              PopupMenuItem(value: 'delete', child: Text('ลบโลกนี้', style: T.ui(13, color: C.danger))),
            ],
          ),
        ]),
      ],
    );

    if (stats.total == 0) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        const SizedBox(height: 28),
        Text('โลกนี้ยังว่างอยู่', style: T.serif(18, w: FontWeight.w600)),
        const SizedBox(height: 10),
        if (onNewEntry != null)
          Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: onNewEntry, child: const Text('+ สร้างรายการแรก'))),
      ]);
    }

    final relations = ref.watch(worldRelationsProvider).value?.length ?? 0;
    final timeline = ref.watch(timelineProvider).value ?? const <TimelineItem>[];
    final yearLabel = ref.watch(calendarProvider).yearLabel;

    var span = 'ยังไม่มีเหตุการณ์ที่ระบุปี';
    if (timeline.isNotEmpty) {
      final years = [for (final t in timeline) ...[t.start.year, t.end?.year ?? t.start.year]]..sort();
      final range = years.first == years.last ? '${years.first}' : '${years.first}–${years.last}';
      span = 'ครอบคลุม${yearLabel.isEmpty ? 'ปี' : yearLabel} $range';
    }

    final toCheck = stats.orphans.length + stats.brokenLinks.length;
    final total = _StatCard(
      id: 'total',
      value: stats.total,
      label: 'รายการทั้งหมด',
      note: 'เพิ่ม ${stats.addedThisWeek} รายการใน 7 วัน',
    );
    final related = _StatCard(id: 'relations', value: relations, label: 'ความสัมพันธ์', note: 'ไม่รวมลิงก์ [[ ]]', onTap: onOpenGraph);
    final events = _StatCard(id: 'events', value: timeline.length, label: 'เหตุการณ์ในไทม์ไลน์', note: span, onTap: onOpenTimeline);
    final check = _StatCard(
      id: 'check',
      value: toCheck,
      label: 'ต้องตรวจสอบ',
      note: 'กำพร้า ${stats.orphans.length} · ลิงก์เสีย ${stats.brokenLinks.length}',
      alert: toCheck > 0,
    );

    final types = _Panel(title: 'แยกตามประเภท', child: _TypeBars(stats: stats));
    final statuses = _Panel(title: 'สถานะ', child: _StatusSplit(stats: stats));
    final checks = _Panel(title: 'ต้องตรวจสอบ', child: _Checks(stats: stats, onOpen: onOpen));
    final recent = _Panel(
      title: 'แก้ไขล่าสุด',
      child: Column(children: [for (final e in stats.recent.take(4)) _RecentRow(entry: e, onTap: () => onOpen(e))]),
    );

    return LayoutBuilder(builder: (context, box) {
      // Phone and narrow windows: two by two (three across breaks Thai words mid-line).
      final cardRows = box.maxWidth < 640
          ? [
              [total, related],
              [events, check],
            ]
          : [
              [total, related, events, check],
            ];
      Widget stack(List<Widget> panels) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < panels.length; i++) ...[if (i > 0) const SizedBox(height: 16), panels[i]],
          ]);

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        const SizedBox(height: 20),
        for (final row in cardRows) ...[
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < row.length; i++) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: row[i])],
            ]),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        if (box.maxWidth < 640)
          stack([types, statuses, checks, recent])
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 6, child: stack([types, statuses])),
            const SizedBox(width: 16),
            Expanded(flex: 5, child: stack([checks, recent])),
          ]),
      ]);
    });
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.id, required this.value, required this.label, required this.note, this.alert = false, this.onTap});
  final String id;
  final int value;
  final String label;
  final String note;
  final bool alert;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: ValueKey('stat-$id'),
      color: C.bgPanel,
      shape: RoundedRectangleBorder(borderRadius: R.c(12), side: BorderSide(color: C.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$value', style: T.serif(34, w: FontWeight.w700, h: 1.3, color: alert ? C.accent : C.ink)),
            Text(label, style: T.ui(13, w: FontWeight.w500, color: C.inkSoft)),
            const SizedBox(height: 2),
            Text(note, style: T.ui(12, color: C.inkFaint)),
          ]),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
        color: C.bgPanel,
        shape: RoundedRectangleBorder(borderRadius: R.c(12), side: BorderSide(color: C.line)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: T.ui(12, w: FontWeight.w600, color: C.inkFaint)),
            const SizedBox(height: 10),
            child,
          ]),
        ),
      );
}

class _TypeBars extends StatelessWidget {
  const _TypeBars({required this.stats});
  final WorldStats stats;

  @override
  Widget build(BuildContext context) {
    final max = stats.byType.values.fold<int>(1, (a, b) => b > a ? b : a);
    return Column(children: [
      for (final t in EntryType.values)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            TypeGlyph(t, size: 26),
            const SizedBox(width: 12),
            SizedBox(width: 84, child: Text(typeMeta[t]!.label, style: T.ui(13, w: FontWeight.w500))),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 12,
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(color: C.bgChip, borderRadius: R.c(6)),
                child: FractionallySizedBox(
                  widthFactor: stats.byType[t]! / max,
                  heightFactor: 1,
                  child: DecoratedBox(decoration: BoxDecoration(color: typeMeta[t]!.color, borderRadius: R.c(6))),
                ),
              ),
            ),
            SizedBox(width: 32, child: Text('${stats.byType[t]}', textAlign: TextAlign.right, style: T.ui(13, w: FontWeight.w600, color: C.inkSoft))),
          ]),
        ),
    ]);
  }
}

class _StatusSplit extends StatelessWidget {
  const _StatusSplit({required this.stats});
  final WorldStats stats;

  static const _order = [EntryStatus.canon, EntryStatus.draft, EntryStatus.idea];

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: R.c(7),
        child: SizedBox(
          height: 14,
          child: Row(children: [
            for (final s in _order)
              if (stats.byStatus[s]! > 0) Expanded(flex: stats.byStatus[s]!, child: ColoredBox(color: statusMeta[s]!.bg, child: const SizedBox.expand())),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 20, runSpacing: 8, children: [
        for (final s in _order)
          Row(mainAxisSize: MainAxisSize.min, children: [
            StatusBadge(s),
            const SizedBox(width: 8),
            Text('${stats.byStatus[s]}', style: T.ui(13, color: C.inkSoft)),
          ]),
      ]),
    ]);
  }
}

/// Orphans and broken links in one box.
class _Checks extends ConsumerWidget {
  const _Checks({required this.stats, required this.onOpen});
  final WorldStats stats;
  final void Function(Entry) onOpen;

  Future<void> _showOrphans(BuildContext context) async {
    final picked = await showDialog<Entry>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('รายการกำพร้า', style: T.serif(18, w: FontWeight.w700)),
        children: [
          for (final e in stats.orphans)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, e),
              child: Row(children: [
                TypeGlyph(e.type, size: 26),
                const SizedBox(width: 12),
                Expanded(child: Text(e.title, style: T.ui(14))),
              ]),
            ),
        ],
      ),
    );
    if (picked != null) onOpen(picked);
  }

  Widget _line(IconData icon, Color color, String title, String detail, {required String action, required Key key, required VoidCallback onTap}) => InkWell(
        key: key,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: C.lineSoft))),
          child: Row(children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: T.ui(13, w: FontWeight.w600)),
                Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.ui(12, color: C.inkSoft)),
              ]),
            ),
            const SizedBox(width: 8),
            Text(action, style: T.ui(12, w: FontWeight.w600, color: C.accent)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (stats.orphans.isEmpty && stats.brokenLinks.isEmpty) {
      return Text('ไม่มีรายการกำพร้าหรือลิงก์เสีย', style: T.ui(13, color: C.inkSoft));
    }
    final broken = stats.brokenLinks.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(children: [
      if (stats.orphans.isNotEmpty)
        _line(
          Icons.warning_amber_rounded,
          C.accent,
          'รายการกำพร้า ${stats.orphans.length} รายการ',
          'ยังไม่มีรายการอื่นลิงก์ถึง — ${stats.orphans.map((e) => e.title).join(', ')}',
          action: 'ดู',
          key: const ValueKey('check-orphans'),
          onTap: () => _showOrphans(context),
        ),
      for (final b in broken.take(8))
        _line(
          Icons.link_off,
          C.danger,
          'ลิงก์เสีย [[${b.key}]]',
          'ใช้ใน ${b.value} รายการ',
          action: 'สร้างรายการ',
          key: ValueKey('check-broken-${b.key}'),
          onTap: () async {
            final e = await createFromBrokenLink(context, ref, b.key);
            if (e != null) onOpen(e);
          },
        ),
      if (broken.length > 8)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('และลิงก์เสียอีก ${broken.length - 8} ชื่อ', style: T.ui(12, color: C.inkFaint)),
        ),
    ]);
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.entry, required this.onTap});
  final Entry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: C.lineSoft))),
          child: Row(children: [
            TypeGlyph(entry.type, size: 30),
            const SizedBox(width: 12),
            Expanded(child: Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.ui(13, w: FontWeight.w600))),
            const SizedBox(width: 8),
            Text(relativeTime(entry.updated), style: T.ui(12, color: C.inkFaint)),
          ]),
        ),
      );
}
