import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsl_writer_tools/data/database.dart';
import 'package:nsl_writer_tools/data/repository.dart';

void main() {
  test('watchers that run side by side each see their own tables change', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final repo = Repository(db);
    final w = await repo.createWorld('w');
    final a = await repo.createEntry(worldId: w.id, type: EntryType.event, title: 'a');
    final b = await repo.createEntry(worldId: w.id, type: EntryType.event, title: 'b');
    Future<void> tick() => Future<void>.delayed(const Duration(milliseconds: 100));

    final timeline = repo.watchTimeline(w.id).listen((_) {});
    final seen = <int>[];
    final constraints = repo.watchConstraintsOfWorld(w.id).listen((l) => seen.add(l.length));
    await tick();
    await repo.setOrdering(a.id, [OrderInput(otherId: b.id, after: true)]);
    await tick();
    await repo.setOrdering(a.id, []);
    await tick();
    expect(seen, [0, 1, 0]);

    await timeline.cancel();
    await constraints.cancel();
    await db.close();
  });
}
