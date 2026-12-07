import 'dart:convert';

import 'pp_db.dart';
import 'pp_models.dart';

/// Where found treasures go. A Jurnal Alam sink replaces this one when that
/// feature lands (design G7).
abstract class TrophySink {
  /// Records a finished hunt and returns how many treasures there are now.
  Future<int> add(PpTrophy trophy);

  Future<List<PpTrophy>> list();

  /// Merges the server's list (the source of truth for synced plays).
  Future<void> merge(List<PpTrophy> server);
}

class LocalTrophySink implements TrophySink {
  static const _key = 'trophies';

  final PpDb db;

  LocalTrophySink(this.db);

  @override
  Future<List<PpTrophy>> list() async {
    final raw = await db.kv(_key);
    if (raw == null) return [];
    return [
      for (final t in jsonDecode(raw) as List) PpTrophy.fromJson(asJson(t)),
    ]..sort((a, b) => b.finishedAt.compareTo(a.finishedAt));
  }

  Future<void> _write(Iterable<PpTrophy> trophies) async {
    final sorted = trophies.toList()
      ..sort((a, b) => b.finishedAt.compareTo(a.finishedAt));
    await db.setKv(
      _key,
      jsonEncode([for (final t in sorted.take(100)) t.toJson()]),
    );
  }

  @override
  Future<int> add(PpTrophy trophy) async {
    final all = {for (final t in await list()) t.playId: t};
    all.putIfAbsent(trophy.playId, () => trophy);
    await _write(all.values);
    return all.length;
  }

  @override
  Future<void> merge(List<PpTrophy> server) async {
    final all = {for (final t in await list()) t.playId: t};
    for (final t in server) {
      all[t.playId] = t;
    }
    await _write(all.values);
  }
}
