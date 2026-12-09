import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../data/seed.dart';
import '../providers.dart';
import '../theme.dart';
import 'actions.dart';
import 'app_rail.dart';
import 'backup_actions.dart';
import 'entry_detail.dart';
import 'entry_editor.dart';
import 'entry_list.dart';
import 'graph_view.dart';
import 'quick_search.dart';
import 'timeline_view.dart';
import 'world_dashboard.dart';

/// PC layout: list | content | backlinks, with keyboard shortcuts.
class DesktopShell extends ConsumerStatefulWidget {
  const DesktopShell({super.key, this.initialId});
  final String? initialId;

  @override
  ConsumerState<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends ConsumerState<DesktopShell> {
  final _search = FocusNode();
  final _searchCtl = TextEditingController();
  final _editorKey = GlobalKey<EntryEditorState>();

  @override
  void initState() {
    super.initState();
    if (widget.initialId != null) {
      Future.microtask(() => ref.read(selectedIdProvider.notifier).set(widget.initialId));
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _searchCtl.dispose();
    super.dispose();
  }

  /// Back to the no-entry views (overview, timeline or graph).
  void _showMain(MainView view) {
    ref.read(editingProvider.notifier).set(false);
    ref.read(selectedIdProvider.notifier).set(null);
    ref.read(mainViewProvider.notifier).set(view);
  }

  void _palette() => showQuickSearch(
        context,
        onOpen: (e) => openEntry(ref, e),
        actions: [
          QuickAction('สร้างรายการใหม่', Icons.add, _new),
          QuickAction('ภาพรวม', Icons.dashboard_outlined, () => _showMain(MainView.overview)),
          QuickAction('ไทม์ไลน์', Icons.timeline, () => _showMain(MainView.timeline)),
          QuickAction('กราฟ', Icons.hub_outlined, () => _showMain(MainView.graph)),
          QuickAction('ตั้งค่า', Icons.settings_outlined, () => showSettingsDialog(context)),
        ],
      );

  Future<void> _new() async {
    final e = await createNewEntry(ref);
    if (e != null) ref.read(editingProvider.notifier).set(true);
  }

  @override
  Widget build(BuildContext context) {
    final world = ref.watch(activeWorldProvider);
    final entry = ref.watch(selectedEntryProvider);
    final editing = ref.watch(editingProvider) && entry != null;
    final total = ref.watch(allEntriesProvider).length;
    final view = ref.watch(mainViewProvider);
    ref.listen(queryProvider, (_, q) {
      if (_searchCtl.text != q) _searchCtl.text = q; // e.g. "clear filters"
    });
    void open(e) => openEntry(ref, e);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): _search.requestFocus,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): _palette,
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): _new,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () => _editorKey.currentState?.flush(),
        // Esc leaves edit mode, or goes back to the overview. Not while typing in a text field.
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_search.hasFocus) {
            _search.unfocus();
          } else if (ref.read(editingProvider)) {
            _editorKey.currentState?.flush();
            ref.read(editingProvider.notifier).set(false);
          } else {
            ref.read(selectedIdProvider.notifier).set(null);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: C.bg,
          body: Row(children: [
            AppRail(
              worldName: world?.name ?? '…',
              onWorld: () => showWorldDialog(context, ref),
              items: [
                RailItem(icon: Icons.dashboard_outlined, label: 'ภาพรวม', keyName: 'rail-overview', selected: entry == null && view == MainView.overview, onTap: () => _showMain(MainView.overview)),
                RailItem(icon: Icons.timeline, label: 'ไทม์ไลน์', keyName: 'rail-timeline', selected: entry == null && view == MainView.timeline, onTap: () => _showMain(MainView.timeline)),
                RailItem(icon: Icons.hub_outlined, label: 'กราฟ', keyName: 'rail-graph', selected: entry == null && view == MainView.graph, onTap: () => _showMain(MainView.graph)),
              ],
              bottom: [
                RailItem(icon: Icons.settings_outlined, label: 'ตั้งค่า', keyName: 'rail-settings', selected: false, onTap: () => showSettingsDialog(context)),
              ],
            ),
            Container(
              width: 340,
              decoration: BoxDecoration(color: C.bgPanel, border: Border(right: BorderSide(color: C.line))),
              child: Column(children: [
                _ListHeader(search: _search, controller: _searchCtl, total: total, worldName: world?.name ?? '…', onNew: _new),
                const TypeChips(),
                const FilterBar(),
                Expanded(child: EntryListView(onOpen: open)),
              ]),
            ),
            Expanded(
              child: Column(children: [
                _TopBar(entry: entry, view: view, editing: editing, onPalette: _palette, onFlush: () => _editorKey.currentState?.flush()),
                Divider(height: 1, color: C.line),
                Expanded(
                  // Stretch: otherwise a short page is centred vertically in the column.
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: entry == null
                      ? (total == 0
                          ? EmptyWorld(onCreate: _new)
                          : view == MainView.graph
                              ? GraphView(onOpen: open) // uses the whole column, no padding
                              : SingleChildScrollView(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: view == MainView.overview ? 1100 : 720),
                                  child: Padding(
                                    padding: view == MainView.overview ? const EdgeInsets.fromLTRB(32, 28, 32, 40) : const EdgeInsets.fromLTRB(40, 36, 40, 60),
                                    child: view == MainView.timeline
                                        ? TimelineView(onOpen: open)
                                        : WorldDashboard(
                                            onOpen: open,
                                            onNewEntry: _new,
                                            onOpenTimeline: () => _showMain(MainView.timeline),
                                            onOpenGraph: () => _showMain(MainView.graph),
                                          ),
                                  ),
                                ),
                              ),
                            ))
                      : SingleChildScrollView(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 720),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(40, 36, 40, 60),
                                child: editing
                                    ? KeyedSubtree(
                                        // New state (fresh controllers) per entry.
                                        key: ValueKey(entry.id),
                                        child: EntryEditor(
                                          key: _editorKey,
                                          entry: entry,
                                          onDone: () => ref.read(editingProvider.notifier).set(false),
                                        ),
                                      )
                                    : Align(
                                        alignment: Alignment.topLeft,
                                        child: EntryContent(entry: entry, onOpen: open, relationsInline: false),
                                      ),
                              ),
                            ),
                          ),
                        ),
                ),
                if (entry != null) BacklinksPanel(entry: entry, onOpen: open),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Header of the list column: world switcher, "new" button and the search box.
class _ListHeader extends ConsumerWidget {
  const _ListHeader({required this.search, required this.controller, required this.total, required this.worldName, required this.onNew});
  final FocusNode search;
  final TextEditingController controller;
  final int total;
  final String worldName;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              key: const ValueKey('list-world'),
              borderRadius: R.c(6),
              onTap: () => showWorldDialog(context, ref),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('โลก · $total รายการ', style: T.ui(12, w: FontWeight.w600, color: C.inkFaint)),
                Row(children: [
                  Flexible(child: Text(worldName, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.serif(20, w: FontWeight.w700, h: 1.3))),
                  const SizedBox(width: 4),
                  Icon(Icons.expand_more, size: 18, color: C.inkFaint),
                ]),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: onNew, icon: const Icon(Icons.add, size: 18), label: Text('ใหม่', style: T.ui(14, w: FontWeight.w600, color: C.bg))),
        ]),
        const SizedBox(height: 12),
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: C.bg, border: Border.all(color: C.lineInput), borderRadius: R.c(10)),
          child: Row(children: [
            Icon(Icons.search, size: 18, color: C.inkFaint),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                focusNode: search,
                controller: controller,
                onChanged: ref.read(queryProvider.notifier).set,
                style: T.ui(14),
                decoration: InputDecoration(hintText: 'ค้นหาชื่อ เนื้อหา หรือแท็ก', hintStyle: T.ui(14, color: C.inkFaint)),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(border: Border.all(color: C.lineInput), borderRadius: R.c(4)),
              child: Text('Ctrl F', style: T.mono(11, w: FontWeight.w500)),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Bar above the content: where you are, search, and the open entry's actions.
class _TopBar extends ConsumerWidget {
  const _TopBar({required this.entry, required this.view, required this.editing, required this.onPalette, required this.onFlush});
  final Entry? entry;
  final MainView view;
  final bool editing;
  final VoidCallback onPalette;
  final VoidCallback onFlush;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedProvider);
    final here = entry != null
        ? [typeMeta[entry!.type]!.label, entry!.title]
        : [const {MainView.overview: 'ภาพรวมโลก', MainView.timeline: 'ไทม์ไลน์', MainView.graph: 'กราฟ'}[view]!];
    return Container(
      height: 60,
      color: C.bg,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: LayoutBuilder(
        builder: (context, box) => Row(children: [
          Expanded(
            child: Row(children: [
              for (var i = 0; i < here.length; i++) ...[
                if (i > 0) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.chevron_right, size: 16, color: C.inkFaint)),
                Flexible(
                  child: Text(here[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.ui(13, w: i == here.length - 1 ? FontWeight.w600 : FontWeight.w400, color: i == here.length - 1 ? C.ink : C.inkFaint)),
                ),
              ],
            ]),
          ),
          if (editing || !saved) ...[
            const SizedBox(width: 12),
            Text(saved ? '● บันทึกแล้ว' : '○ กำลังบันทึก…', style: T.ui(12, color: saved ? C.saved : C.inkFaint)),
          ],
          const SizedBox(width: 16),
          InkWell(
            key: const ValueKey('open-palette'),
            borderRadius: R.c(10),
            onTap: onPalette,
            child: Container(
              // Shrinks with the window so the entry's buttons always fit.
              width: (box.maxWidth * .36).clamp(120, 300),
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: C.bg, border: Border.all(color: C.lineInput), borderRadius: R.c(10)),
              child: Row(children: [
                Icon(Icons.search, size: 18, color: C.inkFaint),
                const SizedBox(width: 8),
                Expanded(child: Text('ค้นหาทั้งโลก…', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.ui(13, color: C.inkFaint))),
                if (box.maxWidth >= 620)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(border: Border.all(color: C.lineInput), borderRadius: R.c(4)),
                    child: Text('Ctrl K', style: T.mono(11, w: FontWeight.w500)),
                  ),
              ]),
            ),
          ),
          if (entry == null && view == MainView.overview) ...[
            const SizedBox(width: 12),
            OutlinedButton.icon(
              key: const ValueKey('backup-now'),
              onPressed: () => backupNow(context, ref),
              icon: const Icon(Icons.file_download_outlined, size: 18),
              label: Text('สำรองตอนนี้', style: T.ui(13, w: FontWeight.w500)),
            ),
          ],
          if (entry != null) ...[
            const SizedBox(width: 12),
            if (editing)
              FilledButton(
                onPressed: () {
                  onFlush();
                  ref.read(editingProvider.notifier).set(false);
                },
                child: Text('เสร็จ', style: T.ui(13, color: C.bg, w: FontWeight.w600)),
              )
            else ...[
              OutlinedButton.icon(
                key: const ValueKey('entry-edit'),
                onPressed: () => ref.read(editingProvider.notifier).set(true),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text('แก้ไข', style: T.ui(13, w: FontWeight.w500)),
              ),
              const SizedBox(width: 4),
              _EntryMenu(entry: entry!),
            ],
          ],
        ]),
      ),
    );
  }
}

class _EntryMenu extends ConsumerWidget {
  const _EntryMenu({required this.entry});
  final Entry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      key: const ValueKey('entry-menu'),
      tooltip: 'เมนูเพิ่มเติม',
      icon: const Icon(Icons.more_horiz),
      onSelected: (v) async {
        final repo = ref.read(repositoryProvider);
        final selection = ref.read(selectedIdProvider.notifier);
        if (v == 'md') {
          await exportEntryMarkdown(context, ref, entry);
        } else if (v == 'copy') {
          selection.set((await repo.duplicateEntry(entry.id)).id);
        } else if (v == 'delete' && await confirmDelete(context, entry)) {
          selection.set(null);
          await repo.deleteEntry(entry.id);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'copy', child: Text('ทำสำเนา', style: T.ui(13))),
        PopupMenuItem(value: 'md', child: Text('ส่งออก .md', style: T.ui(13))),
        PopupMenuItem(value: 'delete', child: Text('ลบ', style: T.ui(13, color: C.danger))),
      ],
    );
  }
}

/// Shown when the active world has no entries yet.
class EmptyWorld extends ConsumerWidget {
  const EmptyWorld({super.key, required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('โลกนี้ยังว่างอยู่', style: T.serif(22, w: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('เริ่มจากสร้างตัวละคร สถานที่ หรือกฎของโลกสักอย่าง',
              textAlign: TextAlign.center, style: T.ui(14, color: C.inkSoft)),
          const SizedBox(height: 20),
          // Wrap, not Row: two buttons don't fit side by side at 360px.
          Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
            FilledButton(onPressed: onCreate, child: const Text('+ สร้างรายการแรก')),
            OutlinedButton(
              onPressed: () {
                final w = ref.read(activeWorldProvider);
                if (w != null) seedSampleWorld(ref.read(repositoryProvider), w.id);
              },
              child: const Text('โหลดข้อมูลตัวอย่าง'),
            ),
          ]),
        ]),
      ),
    );
  }
}
