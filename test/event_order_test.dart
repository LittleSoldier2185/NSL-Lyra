import 'package:flutter_test/flutter_test.dart';
import 'package:nsl_writer_tools/core/event_order.dart';

OrderConstraint after(String id, String e, String o, {int? min, int? max}) => OrderConstraint(id: id, entryId: e, otherId: o, after: true, minGap: min, maxGap: max);
OrderConstraint before(String id, String e, String o, {int? min, int? max}) => OrderConstraint(id: id, entryId: e, otherId: o, after: false, minGap: min, maxGap: max);

void main() {
  const war = 'war', guild = 'guild', orf = 'orf', take = 'take', port = 'port';

  test('display order follows the conditions when year ranges tie', () {
    final cs = [after('a', 'z', war), after('b', 'a', 'z')];
    final r = solveOrder({war: 312, port: 340}, cs);
    final keys = {for (final id in ['a', 'z']) id: r.placements[id]!.sortKey!};
    expect(mergeOrder([(war, 312), (port, 340)], keys, cs), [war, 'z', 'a', port]);
  });

  test('display order: a condition beats the sort key', () {
    // x has only an upper bound (key 319.5), y only the lower bound 310 (key 310.5), yet x is before y.
    final cs = [before('a', 'x', port), after('b', 'y', war), after('c', 'y', 'x')];
    final r = solveOrder({war: 310, port: 320}, cs);
    final keys = {for (final id in ['x', 'y']) id: r.placements[id]!.sortKey!};
    final out = mergeOrder([(war, 310), (port, 320)], keys, cs);
    expect(out.indexOf('x'), lessThan(out.indexOf('y')));
    expect(out.indexOf(war), lessThan(out.indexOf(port)));
  });

  test('"after" a dated event gives an open-ended range', () {
    final r = solveOrder({war: 312}, [after('c1', take, war)]);
    expect(r.conflicts, isEmpty);
    expect(r.placements[take]!.lo, 312);
    expect(r.placements[take]!.hi, isNull);
    expect(r.placements[take]!.dated, isFalse);
  });

  test('between two dated events: range of both', () {
    final r = solveOrder({guild: 305, war: 312}, [after('a', orf, guild), before('b', orf, war)]);
    expect(r.conflicts, isEmpty);
    expect((r.placements[orf]!.lo, r.placements[orf]!.hi), (305, 312));
  });

  test('min / max gap narrow the range', () {
    final r = solveOrder({war: 312}, [after('a', take, war, min: 2, max: 10)]);
    expect((r.placements[take]!.lo, r.placements[take]!.hi), (314, 322));
  });

  test('chain: the range travels through undated events', () {
    final r = solveOrder({war: 312, port: 340}, [after('a', take, war), before('b', take, port), after('c', orf, take, min: 1)]);
    expect((r.placements[take]!.lo, r.placements[take]!.hi), (312, 340));
    expect(r.placements[orf]!.lo, 313);
    expect(r.placements[orf]!.hi, isNull); // hi: orf is after take, and take's upper bound does not bound orf
  });

  test('"before" only gives an upper bound', () {
    final r = solveOrder({war: 312}, [before('a', take, war)]);
    expect((r.placements[take]!.lo, r.placements[take]!.hi), (null, 312));
    expect(r.placements[take]!.sortKey, 311.5);
  });

  test('a cycle is reported and nothing is dropped from the result', () {
    final r = solveOrder({war: 312}, [after('a', take, orf), after('b', orf, take), after('c', guild, war)]);
    expect(r.conflicts.map((c) => c.reason), contains(OrderConflictReason.cycle));
    expect(r.conflictedEntries, containsAll([take, orf]));
    expect(r.conflictedEntries, isNot(contains(guild)));
    expect(r.placements[guild]!.lo, 312); // the unrelated constraint is still solved
  });

  test('a self-reference is a cycle', () {
    final r = solveOrder({}, [after('a', take, take)]);
    expect(r.conflicts.single.reason, OrderConflictReason.cycle);
  });

  test('dated events that contradict a constraint are reported', () {
    final r = solveOrder({war: 312, take: 300}, [after('a', take, war)]);
    expect(r.conflicts.single.reason, OrderConflictReason.impossible);
    expect(r.conflictedConstraints, {'a'});
    expect(r.placements[take]!.lo, 300); // the event keeps its own date
  });

  test('a gap that cannot be met is reported', () {
    final r = solveOrder({guild: 305, war: 312}, [after('a', orf, guild, min: 10), before('b', orf, war)]);
    expect(r.conflicts, isNotEmpty);
    expect(r.conflictedConstraints, containsAll(['a', 'b']));
  });

  test('same year counts as consistent for after / before', () {
    final r = solveOrder({war: 312, take: 312}, [after('a', take, war)]);
    expect(r.conflicts, isEmpty);
  });

  test('no constraints reach the event: it stays unplaced', () {
    final r = solveOrder({war: 312}, []);
    expect(r.placements.containsKey(take), isFalse);
    expect(const Placement().placed, isFalse);
  });

  test('negative years and large chains converge', () {
    final cs = [for (var i = 1; i < 200; i++) after('c$i', 'e$i', 'e${i - 1}', min: 1)];
    final r = solveOrder({'e0': -50}, cs);
    expect(r.conflicts, isEmpty);
    expect(r.placements['e199']!.lo, 149);
  });
}
