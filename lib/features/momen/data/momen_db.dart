import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The local Momen database (design D6). Only `MomenRepository` writes to it.
class MomenDb {
  static const fileName = 'momen.db';

  final DatabaseFactory _factory;
  final Future<String> Function() _path;
  bool _memory = false;
  Database? _db;
  Future<Database>? _opening;

  MomenDb({DatabaseFactory? factory, Future<String> Function()? path})
    : _factory = factory ?? databaseFactory,
      _path = path ?? (() async => p.join(await getDatabasesPath(), fileName));

  /// In-memory database for tests.
  MomenDb.memory(DatabaseFactory factory)
    : _factory = factory,
      _memory = true,
      _path = (() async => inMemoryDatabasePath);

  Future<Database> get database => _db != null
      ? Future.value(_db)
      : _opening ??= _open().then((d) => _db = d);

  Future<Database> _open() async => _factory.openDatabase(
    await _path(),
    options: OpenDatabaseOptions(
      singleInstance: !_memory,
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys=ON'),
      onCreate: (db, v) async {
        await db.execute('''CREATE TABLE moments(
          id TEXT PRIMARY KEY, child_id TEXT NOT NULL, kind TEXT NOT NULL,
          tag TEXT, source TEXT, moment_date TEXT NOT NULL, body TEXT NOT NULL,
          version INTEGER NOT NULL DEFAULT 0, deleted INTEGER NOT NULL DEFAULT 0,
          dirty INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL)''');
        await db.execute(
          'CREATE INDEX moments_child ON moments(child_id, deleted, moment_date)',
        );
        await db.execute('''CREATE TABLE moment_media(
          moment_id TEXT NOT NULL, n INTEGER NOT NULL, kind TEXT NOT NULL,
          local_path TEXT, thumb_path TEXT, drive_file_id TEXT,
          upload_state TEXT NOT NULL DEFAULT 'none', bytes INTEGER NOT NULL DEFAULT 0,
          sha256 TEXT NOT NULL DEFAULT '', w INTEGER, h INTEGER, duration_ms INTEGER,
          PRIMARY KEY(moment_id, n),
          FOREIGN KEY(moment_id) REFERENCES moments(id) ON DELETE CASCADE)''');
        await db.execute('''CREATE TABLE sync_queue(
          id INTEGER PRIMARY KEY AUTOINCREMENT, op TEXT NOT NULL, ref TEXT NOT NULL,
          attempts INTEGER NOT NULL DEFAULT 0, next_at TEXT NOT NULL,
          UNIQUE(op, ref))''');
        await db.execute('CREATE TABLE momen_kv(k TEXT PRIMARY KEY, v TEXT)');
        await db.execute(
          'CREATE TABLE pending_records(id TEXT PRIMARY KEY, json TEXT NOT NULL)',
        );
      },
    ),
  );

  Future<void> close() async {
    await _db?.close();
    _db = null;
    _opening = null;
  }

  /// Account deletion: removes the database file.
  Future<void> destroy() async {
    final path = await _path();
    await close();
    if (path != inMemoryDatabasePath) await _factory.deleteDatabase(path);
  }
}
