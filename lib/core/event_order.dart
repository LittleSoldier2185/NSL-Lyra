/// Relative ordering of timeline events ("after the flood war", "before the guild falls").
///
/// Works in whole years only — the calendar has no month lengths, so finer gaps can't be computed.
/// Pure Dart (no database, no Flutter) so it can be tested alone and reused by sync / export.
library;

/// "[entryId] happens [kind] [otherId]", optionally by at least [minGap] and at most [maxGap] years.
class OrderConstraint {
  const OrderConstraint({required this.id, required this.entryId, required this.otherId, required this.after, this.minGap, this.maxGap});

  final String id;
  final String entryId, otherId;

  /// true = entry is after other; false = entry is before other.
  final bool after;

  /// Years between the two. For "after": entry − other; for "before": other − entry. Null = no limit.
  final int? minGap, maxGap;
}

/// Where an event sits after solving: a year range (either end can be open) and whether it came from its own date.
class Placement {
  const Placement({this.lo, this.hi, this.dated = false});
  final int? lo, hi;
  final bool dated;

  bool get placed => lo != null || hi != null;

  /// Sort key: dated events by year; relative ones just after their lower bound, or just before their upper bound.
  double? get sortKey => dated ? lo!.toDouble() : (lo != null ? lo! + .5 : (hi != null ? hi! - .5 : null));

  @override
  String toString() => 'Placement(${lo ?? '-∞'}..${hi ?? '∞'}${dated ? ', dated' : ''})';
}

/// Why a constraint can't be satisfied.
class OrderConflict {
  const OrderConflict(this.constraintIds, this.entryIds, this.reason);
  final Set<String> constraintIds;
  final Set<String> entryIds;
  final OrderConflictReason reason;
}

enum OrderConflictReason { cycle, impossible }

class OrderResult {
  const OrderResult(this.placements, this.conflicts);
  final Map<String, Placement> placements;
  final List<OrderConflict> conflicts;

  Set<String> get conflictedEntries => {for (final c in conflicts) ...c.entryIds};
  Set<String> get conflictedConstraints => {for (final c in conflicts) ...c.constraintIds};
}

/// [dated] maps an entry id to the year its own date starts in. Constraints that mention an
/// entry that is neither dated nor part of any other constraint simply leave it unplaced.
/// Constraints are never dropped: conflicting ones are reported, and everything else is still solved.
OrderResult solveOrder(Map<String, int> dated, List<OrderConstraint> constraints) {
  final conflicts = <OrderConflict>[];

  // 1. Logical cycles in the order graph (a before b before … before a), whatever the gaps.
  final cyc = _cycleMembers(constraints);
  final badIds = <String>{};
  if (cyc.entries.isNotEmpty) {
    final cs = {for (final c in constraints) if (cyc.entries.contains(c.entryId) && cyc.entries.contains(c.otherId) && cyc.edgesInCycle(c)) c.id};
    badIds.addAll(cs);
    conflicts.add(OrderConflict(cs, {...cyc.entries}, OrderConflictReason.cycle));
  }
  final usable = [for (final c in constraints) if (!badIds.contains(c.id)) c];

  // 2. Bounds by relaxation (difference constraints). Open ends stay null.
  final lo = <String, int?>{}, hi = <String, int?>{};
  for (final e in {for (final c in usable) ...[c.entryId, c.otherId], ...dated.keys}) {
    final y = dated[e];
    lo[e] = y;
    hi[e] = y;
  }
  bool raiseLo(String e, int v) {
    if (lo[e] == null || v > lo[e]!) {
      lo[e] = v;
      return true;
    }
    return false;
  }

  bool lowerHi(String e, int v) {
    if (hi[e] == null || v < hi[e]!) {
      hi[e] = v;
      return true;
    }
    return false;
  }

  final limit = lo.length * 2 + 4;
  var changed = true;
  for (var round = 0; changed && round < limit; round++) {
    changed = false;
    for (final c in usable) {
      // d = (later − earlier). "after": entry is later; "before": entry is earlier.
      final later = c.after ? c.entryId : c.otherId, earlier = c.after ? c.otherId : c.entryId;
      final min = c.minGap ?? 0, max = c.maxGap;
      if (lo[earlier] != null) changed |= raiseLo(later, lo[earlier]! + min);
      if (hi[later] != null) changed |= lowerHi(earlier, hi[later]! - min);
      if (max != null) {
        if (hi[earlier] != null) changed |= lowerHi(later, hi[earlier]! + max);
        if (lo[later] != null) changed |= raiseLo(earlier, lo[later]! - max);
      }
    }
  }

  // 3. A dated event may not move; the bounds that crossed over show what can't be satisfied.
  final impossible = <String>{};
  for (final c in usable) {
    final later = c.after ? c.entryId : c.otherId, earlier = c.after ? c.otherId : c.entryId;
    final min = c.minGap ?? 0, max = c.maxGap;
    final l = lo[later], h = hi[later], el = lo[earlier], eh = hi[earlier];
    final tooEarly = h != null && el != null && h < el + min;
    final tooLate = max != null && l != null && eh != null && l > eh + max;
    if (tooEarly || tooLate) impossible.add(c.id);
  }
  for (final e in lo.keys) {
    final l = lo[e], h = hi[e];
    if (l != null && h != null && l > h) {
      for (final c in usable) {
        if (c.entryId == e || c.otherId == e) impossible.add(c.id);
      }
    }
  }
  if (impossible.isNotEmpty) {
    final ents = <String>{};
    for (final c in usable) {
      if (impossible.contains(c.id)) ents.addAll([c.entryId, c.otherId]);
    }
    conflicts.add(OrderConflict(impossible, ents, OrderConflictReason.impossible));
  }

  final placements = <String, Placement>{
    for (final e in lo.keys)
      e: Placement(
        lo: (lo[e] != null && hi[e] != null && lo[e]! > hi[e]!) ? dated[e] ?? hi[e] : lo[e],
        hi: (lo[e] != null && hi[e] != null && lo[e]! > hi[e]!) ? dated[e] ?? hi[e] : hi[e],
        dated: dated.containsKey(e),
      ),
  };
  return OrderResult(placements, conflicts);
}

/// The order to show events in: [dated] (already sorted by their own dates) with the undated ones in
/// [relative] (id → [Placement.sortKey]) slotted in. A usable condition always wins over the sort key,
/// so "A before B" never lists B first, even when both have the same year range.
/// [ignored] are the ids of conditions that are in conflict. Dated events never change places.
List<String> mergeOrder(
  List<(String, int)> dated,
  Map<String, double> relative,
  List<OrderConstraint> constraints, {
  Set<String> ignored = const {},
}) {
  final key = <String, double>{for (final d in dated) d.$1: d.$2.toDouble(), ...relative};
  final rank = <String, int>{for (var i = 0; i < dated.length; i++) dated[i].$1: i};
  final waitsFor = <String, Set<String>>{for (final id in key.keys) id: {}};
  for (var i = 1; i < dated.length; i++) {
    waitsFor[dated[i].$1]!.add(dated[i - 1].$1);
  }
  for (final c in constraints) {
    if (ignored.contains(c.id) || !key.containsKey(c.entryId) || !key.containsKey(c.otherId)) continue;
    if (rank.containsKey(c.entryId) && rank.containsKey(c.otherId)) continue;
    final later = c.after ? c.entryId : c.otherId, earlier = c.after ? c.otherId : c.entryId;
    waitsFor[later]!.add(earlier);
  }
  int compare(String a, String b) {
    final k = key[a]!.compareTo(key[b]!);
    if (k != 0) return k;
    final r = (rank[a] ?? dated.length).compareTo(rank[b] ?? dated.length);
    return r != 0 ? r : a.compareTo(b);
  }

  final left = key.keys.toList()..sort(compare);
  final out = <String>[], done = <String>{};
  while (left.isNotEmpty) {
    // Falls back to the sort key if dates within one year leave nothing free.
    final next = left.firstWhere((id) => done.containsAll(waitsFor[id]!), orElse: () => left.first);
    left.remove(next);
    done.add(next);
    out.add(next);
  }
  return out;
}

class _Cycles {
  _Cycles(this.entries, this._edges);
  final Set<String> entries;
  final Set<(String, String)> _edges;
  bool edgesInCycle(OrderConstraint c) =>
      _edges.contains(c.after ? (c.otherId, c.entryId) : (c.entryId, c.otherId));
}

/// Entries that lie on a directed cycle of "earlier → later" edges (strongly connected components of size > 1).
_Cycles _cycleMembers(List<OrderConstraint> cs) {
  final adj = <String, Set<String>>{};
  for (final c in cs) {
    final from = c.after ? c.otherId : c.entryId, to = c.after ? c.entryId : c.otherId;
    if (from == to) {
      adj.putIfAbsent(from, () => {}).add(to);
      continue;
    }
    adj.putIfAbsent(from, () => {}).add(to);
    adj.putIfAbsent(to, () => {});
  }
  // Tarjan.
  var index = 0;
  final idx = <String, int>{}, low = <String, int>{}, onStack = <String>{}, stack = <String>[];
  final members = <String>{};
  final edges = <(String, String)>{};
  void strong(String v) {
    idx[v] = low[v] = index++;
    stack.add(v);
    onStack.add(v);
    for (final w in adj[v]!) {
      if (!idx.containsKey(w)) {
        strong(w);
        low[v] = low[v]! < low[w]! ? low[v]! : low[w]!;
      } else if (onStack.contains(w)) {
        low[v] = low[v]! < idx[w]! ? low[v]! : idx[w]!;
      }
    }
    if (low[v] == idx[v]) {
      final comp = <String>[];
      String w;
      do {
        w = stack.removeLast();
        onStack.remove(w);
        comp.add(w);
      } while (w != v);
      if (comp.length > 1 || adj[v]!.contains(v)) {
        members.addAll(comp);
        for (final a in comp) {
          for (final b in adj[a]!) {
            if (comp.contains(b)) edges.add((a, b));
          }
        }
      }
    }
  }

  for (final v in adj.keys.toList()) {
    if (!idx.containsKey(v)) strong(v);
  }
  return _Cycles(members, edges);
}
