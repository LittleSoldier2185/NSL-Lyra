import 'package:flutter/material.dart';

import '../theme.dart';

/// One destination of the left rail.
class RailItem {
  const RailItem({required this.icon, required this.label, required this.selected, required this.onTap, this.keyName});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? keyName;
}

/// PC left rail (84 px): world mark on top, destinations in the middle, utilities at the bottom.
/// Labels are always visible — icons alone were hard to tell apart in the design review.
class AppRail extends StatelessWidget {
  const AppRail({super.key, required this.worldName, required this.onWorld, required this.items, required this.bottom});
  final String worldName;
  final VoidCallback onWorld;
  final List<RailItem> items;
  final List<RailItem> bottom;

  static const double width = 84;

  @override
  Widget build(BuildContext context) {
    Widget tile(RailItem it) => Semantics(
          button: true,
          selected: it.selected,
          label: it.label,
          child: InkWell(
            key: it.keyName == null ? null : ValueKey<String>(it.keyName!),
            borderRadius: R.c(10),
            onTap: it.onTap,
            child: Container(
              width: 68,
              padding: const EdgeInsets.fromLTRB(0, 10, 0, 8),
              decoration: BoxDecoration(color: it.selected ? C.selected : Colors.transparent, borderRadius: R.c(10)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(it.icon, size: 22, color: it.selected ? C.accent : C.inkSoft),
                const SizedBox(height: 4),
                Text(it.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.ui(13, w: it.selected ? FontWeight.w600 : FontWeight.w500, color: it.selected ? C.accent : C.inkSoft)),
              ]),
            ),
          ),
        );
    return Container(
      width: width,
      decoration: BoxDecoration(color: C.bgBar, border: Border(right: BorderSide(color: C.line))),
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(children: [
        Tooltip(
          message: '$worldName · สลับโลก',
          child: InkWell(
            key: const ValueKey('rail-world'),
            borderRadius: R.c(12),
            onTap: onWorld,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: C.accent, borderRadius: R.c(12)),
              child: Text(worldName.isEmpty ? 'ห' : worldName.characters.first, style: T.serif(22, w: FontWeight.w700, color: C.bg)),
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (final it in items) ...[tile(it), const SizedBox(height: 6)],
        const Spacer(),
        for (final it in bottom) ...[tile(it), const SizedBox(height: 6)],
      ]),
    );
  }
}
