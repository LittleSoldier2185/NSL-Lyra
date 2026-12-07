import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../providers.dart';
import '../theme.dart';

/// One non-entry command in the palette (go to a view, create something…).
class QuickAction {
  const QuickAction(this.label, this.icon, this.run);
  final String label;
  final IconData icon;
  final VoidCallback run;
}

/// Ctrl K: search the whole world by title, alias, text or tag and open a result with Enter;
/// ↑ ↓ move, Esc closes. Commands are listed below the entries and filtered by the same text.
Future<void> showQuickSearch(
  BuildContext context, {
  required void Function(Entry) onOpen,
  List<QuickAction> actions = const [],
}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _QuickSearch(onOpen: onOpen, actions: actions),
    );

class _QuickSearch extends ConsumerStatefulWidget {
  const _QuickSearch({required this.onOpen, required this.actions});
  final void Function(Entry) onOpen;
  final List<QuickAction> actions;

  @override
  ConsumerState<_QuickSearch> createState() => _QuickSearchState();
}

class _QuickSearchState extends ConsumerState<_QuickSearch> {
  final _ctl = TextEditingController();
  int _at = 0;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  static const _maxEntries = 8;

  List<Entry> _entries() {
    final q = _ctl.text.trim();
    final all = ref.read(allEntriesProvider);
    if (q.isEmpty) {
      // Most recently edited first, so the palette is useful before anything is typed.
      final recent = [...all]..sort((a, b) => b.updated.compareTo(a.updated));
      return recent.take(_maxEntries).toList();
    }
    return ref.read(repositoryProvider).search(all, q).take(_maxEntries).toList();
  }

  List<QuickAction> _actions() {
    final q = _ctl.text.trim().toLowerCase();
    return q.isEmpty ? widget.actions : widget.actions.where((a) => a.label.toLowerCase().contains(q)).toList();
  }

  void _pick(int i, List<Entry> es, List<QuickAction> as) {
    Navigator.of(context).pop();
    if (i < es.length) {
      widget.onOpen(es[i]);
    } else if (i - es.length < as.length) {
      as[i - es.length].run();
    }
  }

  @override
  Widget build(BuildContext context) {
    final es = _entries(), as = _actions();
    final n = es.length + as.length;
    if (_at >= n) _at = n == 0 ? 0 : n - 1;
    return Dialog(
      alignment: const Alignment(0, -0.6),
      backgroundColor: C.bg,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: R.c(16), side: BorderSide(color: C.line)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowDown): () => setState(() => _at = n == 0 ? 0 : (_at + 1) % n),
            const SingleActivator(LogicalKeyboardKey.arrowUp): () => setState(() => _at = n == 0 ? 0 : (_at - 1 + n) % n),
          },
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(children: [
                Icon(Icons.search, size: 20, color: C.inkFaint),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const ValueKey('quick-search-field'),
                    controller: _ctl,
                    autofocus: true,
                    style: T.ui(16),
                    onChanged: (_) => setState(() => _at = 0),
                    onSubmitted: (_) => n == 0 ? null : _pick(_at, es, as),
                    decoration: InputDecoration(hintText: 'ค้นหาทั้งโลก หรือพิมพ์คำสั่ง', hintStyle: T.ui(16, color: C.inkFaint)),
                  ),
                ),
                Text('Esc', style: T.mono(12)),
              ]),
            ),
            Divider(height: 1, color: C.line),
            Flexible(
              child: n == 0
                  ? Padding(padding: const EdgeInsets.all(24), child: Text('ไม่พบ “${_ctl.text.trim()}”', style: T.ui(14, color: C.inkFaint)))
                  : ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 6), children: [
                      for (var i = 0; i < es.length; i++)
                        _row(
                          selected: i == _at,
                          onTap: () => _pick(i, es, as),
                          lead: Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: typeMeta[es[i].type]!.color, borderRadius: R.c(7)),
                            child: Text(typeMeta[es[i].type]!.label.characters.first, style: T.serif(13, w: FontWeight.w700, color: C.bg)),
                          ),
                          title: es[i].title,
                          trailing: typeMeta[es[i].type]!.label,
                        ),
                      for (var j = 0; j < as.length; j++)
                        _row(
                          selected: es.length + j == _at,
                          onTap: () => _pick(es.length + j, es, as),
                          lead: Icon(as[j].icon, size: 22, color: C.accent),
                          title: as[j].label,
                          trailing: 'คำสั่ง',
                        ),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row({required bool selected, required VoidCallback onTap, required Widget lead, required String title, required String trailing}) =>
      InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: selected ? C.selected : Colors.transparent, borderRadius: R.c(10)),
          child: Row(children: [
            SizedBox(width: 28, height: 28, child: Center(child: lead)),
            const SizedBox(width: 12),
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.ui(15, w: FontWeight.w600))),
            Text(trailing, style: T.ui(12, color: C.inkFaint)),
          ]),
        ),
      );
}
