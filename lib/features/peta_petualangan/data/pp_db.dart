import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The local Peta Petualangan database (`pp.db`): drawings, hunts, play states,
/// downloaded media and small settings.
class PpDb {
  static const fileName = 'pp.db';

  final DatabaseFactory? _factory;
  final Future<String> Function()? _path;
  final bool _memory;
  Database? _db;
  Future<Database>? _opening;

  PpDb({DatabaseFactory? factory, Future<String> Function()? path})
    : _factory = factory,
      _path = path,
      _memory = false;

  /// In-memory database for tests.
  PpDb.memory(DatabaseFactory factory)
    : _factory = factory,
      _path = (() async => inMemoryDatabasePath),
      _memory = true;

  DatabaseFactory get _use => _factory ?? databaseFactory;

  Future<String> _file() async =>
      _path != null
      ? await _path()
      : p.join(await getDatabasesPath(), fileName);

  Future<Database> get database => _db != null
      ? Future.value(_db)
      : _opening ??= _open().then((d) => _db = d);

  Future<Database> _open() async => _use.openDatabase(
    await _file(),
    options: OpenDatabaseOptions(
      singleInstance: !_memory,
      version: 1,
      onCreate: (db, v) async {
        await db.execute('''CREATE TABLE maps(
          id TEXT PRIMARY KEY, doc TEXT NOT NULL, base_doc TEXT,
          base_rev INTEGER NOT NULL DEFAULT 0, dirty INTEGER NOT NULL DEFAULT 0,
          deleted INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE hunts(
          id TEXT PRIMARY KEY, map_id TEXT NOT NULL, json TEXT NOT NULL,
          rev INTEGER NOT NULL DEFAULT 1, dirty INTEGER NOT NULL DEFAULT 0,
          downloaded INTEGER NOT NULL DEFAULT 0)''');
        await db.execute(
          'CREATE TABLE play_state(hunt_key TEXT PRIMARY KEY, json TEXT NOT NULL)',
        );
        await db.execute('''CREATE TABLE media(
          key TEXT PRIMARY KEY, path TEXT NOT NULL, kind TEXT NOT NULL,
          expires_at TEXT)''');
        await db.execute('CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)');
      },
    ),
  );

  Future<String?> kv(String key) async {
    final rows = await (await database).query(
      'kv',
      where: 'k = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['v'] as String?;
  }

  Future<void> setKv(String key, String? value) async {
    final db = await database;
    if (value == null) {
      await db.delete('kv', where: 'k = ?', whereArgs: [key]);
    } else {
      await db.insert('kv', {
        'k': key,
        'v': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  /// Empties every table (account deletion, or another account signing in).
  Future<void> clear() async {
    final db = await database;
    for (final table in ['maps', 'hunts', 'play_state', 'media', 'kv']) {
      await db.delete(table);
    }
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
    _opening = null;
  }

  /// Closes and removes the database file.
  Future<void> destroy() async {
    await close();
    if (!_memory) await _use.deleteDatabase(await _file());
  }
}
