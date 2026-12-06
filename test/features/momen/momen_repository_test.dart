import 'package:arunika_app/features/momen/data/momen_db.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Moment moment(String id, {String? measurementId, bool locked = false}) {
  final body = MomentBody(
    title: 'Judul $id',
    tag: MomentTag.bebas,
    momentDate: DateTime(2026, 3, 1),
    authorLabel: AuthorLabel.bunda,
    measurementId: measurementId,
    locked: locked,
  );
  return Moment(
    id: id,
    childId: 'c1',
    tag: MomentTag.bebas,
    source: 'manual',
    momentDate: DateTime(2026, 3, 1),
    body: body,
    updatedAt: DateTime.utc(2026, 3, 1),
  );
}

void main() {
  sqfliteFfiInit();
  late MomenRepository repo;

  setUp(() {
    repo = MomenRepository(MomenDb.memory(databaseFactoryFfi));
  });

  test('save then list, and a put op is queued', () async {
    await repo.save(moment('m1'));
    final list = await repo.moments('c1');
    expect(list.map((m) => m.id), ['m1']);
    final ops = await repo.dueOps();
    expect(ops.single.op, 'put');
    expect(ops.single.ref, 'm1');
  });

  test('finds the moment attached to a measurement', () async {
    await repo.save(moment('m1', measurementId: 'g-9'));
    await repo.save(moment('m2'));
    expect((await repo.momentForMeasurement('g-9'))?.id, 'm1');
    expect(await repo.momentForMeasurement('g-1'), isNull);
    expect(await repo.measurementIdsWithMoments('c1'), {'g-9'});
  });

  test('a failed op backs off and is not due immediately', () async {
    await repo.save(moment('m1'));
    final op = (await repo.dueOps()).single;
    await repo.failOp(op);
    expect(await repo.dueOps(), isEmpty);
    final later = await repo.dueOps(now: DateTime.now().add(const Duration(hours: 1)));
    expect(later.single.attempts, 1);
  });

  test('delete removes the moment from the timeline', () async {
    await repo.save(moment('m1'));
    await repo.delete('m1');
    expect(await repo.moments('c1'), isEmpty);
  });
}
