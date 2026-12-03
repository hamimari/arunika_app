import 'dart:convert';

import 'package:arunika_app/data/models/response/nature_response.dart';
import 'package:sqflite/sqflite.dart';

/// One find waiting to reach the backend.
class PendingSave {
  /// Made on the device; the backend treats a repeat as the same save, so a
  /// retry after a lost answer can never create a second entry or badge.
  final String clientId;
  final String childId;
  final String identificationId;
  final String speciesId;
  final String placeLabel;

  /// Enough of the answer to draw the journal tile before it syncs.
  final String name;
  final String group;
  final String safetyLevel;
  final bool hasCard;
  final DateTime foundAt;
  final int attempts;

  const PendingSave({
    required this.clientId,
    required this.childId,
    required this.identificationId,
    required this.speciesId,
    required this.name,
    required this.group,
    required this.safetyLevel,
    required this.foundAt,
    this.placeLabel = '',
    this.hasCard = false,
    this.attempts = 0,
  });

  Map<String, Object?> toRow() => {
    'client_id': clientId,
    'child_id': childId,
    'identification_id': identificationId,
    'species_id': speciesId,
    'place_label': placeLabel,
    'name': name,
    'group_code': group,
    'safety_level': safetyLevel,
    'has_card': hasCard ? 1 : 0,
    'found_at': foundAt.toUtc().toIso8601String(),
    'attempts': attempts,
  };

  factory PendingSave.fromRow(Map<String, Object?> row) => PendingSave(
    clientId: row['client_id'] as String,
    childId: row['child_id'] as String,
    identificationId: row['identification_id'] as String? ?? '',
    speciesId: row['species_id'] as String? ?? '',
    placeLabel: row['place_label'] as String? ?? '',
    name: row['name'] as String? ?? '',
    group: row['group_code'] as String? ?? '',
    safetyLevel: row['safety_level'] as String? ?? NatureSafety.care,
    hasCard: (row['has_card'] as int? ?? 0) == 1,
    foundAt:
        DateTime.tryParse(row['found_at'] as String? ?? '') ?? DateTime.now(),
    attempts: (row['attempts'] as int?) ?? 0,
  );

  NatureJournalEntry toEntry() => NatureJournalEntry(
    id: clientId,
    speciesId: speciesId,
    name: name,
    group: group,
    safetyLevel: safetyLevel,
    hasCard: hasCard,
    placeLabel: placeLabel,
    firstFoundAt: foundAt,
    lastFoundAt: foundAt,
    pendingSync: true,
  );
}

/// The journal on the device: the last answer the backend gave, plus finds
/// that have not been sent yet.
///
/// A child who finds something in a park without a signal still sees it in
/// their journal, with a mark that it has not synced; nothing is lost and
/// nothing is counted twice.
class NatureJournalStore {
  static const _dbName = 'nature_journal.db';
  static const _version = 1;

  final Database _db;

  NatureJournalStore(this._db);

  static Future<NatureJournalStore> open({String? path}) async {
    final db = await openDatabase(
      path ?? _dbName,
      version: _version,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE pending_saves (
            client_id         TEXT PRIMARY KEY,
            child_id          TEXT NOT NULL,
            identification_id TEXT NOT NULL,
            species_id        TEXT NOT NULL,
            place_label       TEXT NOT NULL DEFAULT '',
            name              TEXT NOT NULL DEFAULT '',
            group_code        TEXT NOT NULL DEFAULT '',
            safety_level      TEXT NOT NULL DEFAULT 'care',
            has_card          INTEGER NOT NULL DEFAULT 0,
            found_at          TEXT NOT NULL,
            attempts          INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE journal_cache (
            child_id   TEXT PRIMARY KEY,
            payload    TEXT NOT NULL,
            fetched_at TEXT NOT NULL
          )
        ''');
      },
    );
    return NatureJournalStore(db);
  }

  Future<void> close() => _db.close();

  /// Keeps a find to send. Saving the same client id twice replaces the row,
  /// so a retry never queues a second copy.
  Future<void> queueSave(PendingSave save) async {
    await _db.insert(
      'pending_saves',
      save.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<PendingSave>> pending(String childId) async {
    final rows = await _db.query(
      'pending_saves',
      where: 'child_id = ?',
      whereArgs: [childId],
      orderBy: 'found_at ASC',
    );
    return rows.map(PendingSave.fromRow).toList();
  }

  Future<void> markSent(String clientId) async {
    await _db.delete(
      'pending_saves',
      where: 'client_id = ?',
      whereArgs: [clientId],
    );
  }

  Future<void> markAttempted(String clientId) async {
    await _db.rawUpdate(
      'UPDATE pending_saves SET attempts = attempts + 1 WHERE client_id = ?',
      [clientId],
    );
  }

  /// The journal as the backend last gave it, so the screen has something to
  /// show before the first answer arrives.
  Future<void> cacheJournal(
    String childId,
    Map<String, dynamic> payload,
  ) async {
    await _db.insert('journal_cache', {
      'child_id': childId,
      'payload': jsonEncode(payload),
      'fetched_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<NatureJournal?> cachedJournal(String childId) async {
    final rows = await _db.query(
      'journal_cache',
      where: 'child_id = ?',
      whereArgs: [childId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final payload = jsonDecode(rows.first['payload'] as String);
    if (payload is! Map<String, dynamic>) return null;
    return NatureJournal.fromJson(payload);
  }

  /// Clears everything for a child, for account deletion and sign-out.
  Future<void> clear(String childId) async {
    await _db.delete(
      'pending_saves',
      where: 'child_id = ?',
      whereArgs: [childId],
    );
    await _db.delete(
      'journal_cache',
      where: 'child_id = ?',
      whereArgs: [childId],
    );
  }
}
