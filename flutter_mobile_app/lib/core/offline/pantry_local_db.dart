import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite layer for offline pantry access.
///
/// Two tables:
///   * `pantry_cache` — the last known synced snapshot of the user's pantry,
///     read when the device is offline.
///   * `pending_ops` — a FIFO queue of writes (insert/update/delete) made
///     while offline, replayed to Supabase when connectivity returns.
class PantryLocalDb {
  PantryLocalDb._();

  static final PantryLocalDb instance = PantryLocalDb._();

  static const _dbName = 'keep_clear.db';
  static const _dbVersion = 3;

  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;
    final path = p.join(await getDatabasesPath(), _dbName);
    return _db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE pantry_cache (
            id TEXT PRIMARY KEY,
            item_name TEXT NOT NULL,
            category TEXT NOT NULL,
            expiry_date TEXT NOT NULL,
            quantity INTEGER NOT NULL DEFAULT 1,
            status TEXT NOT NULL DEFAULT 'active',
            sync_status TEXT NOT NULL DEFAULT 'synced',
            image_url TEXT,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE pending_ops (
            seq INTEGER PRIMARY KEY AUTOINCREMENT,
            op TEXT NOT NULL,
            item_id TEXT NOT NULL,
            payload TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          // v3 (and v2 upgrades): cache rows may carry the photo URL of the item.
          await db.execute(
            'ALTER TABLE pantry_cache ADD COLUMN image_url TEXT',
          );
        }
      },
    );
  }

  // -- Cache snapshot ------------------------------------------------------

  Future<void> replaceCache(Iterable<Map<String, dynamic>> rows) async {
    final db = await database;
    await db.transaction((txn) async {
      // Keep unsynced offline rows until their queued write has been flushed,
      // and overwrite any local 'pending' row once its synced version arrives.
      await txn.delete('pantry_cache', where: "sync_status != 'pending'");
      for (final row in rows) {
        await txn.insert(
          'pantry_cache',
          _cacheRow(row),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> upsertCacheRow(Map<String, dynamic> row) async {
    final db = await database;
    await db.insert(
      'pantry_cache',
      _cacheRow(row),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> readCache() async {
    final db = await database;
    final rows = await db.query('pantry_cache', orderBy: 'expiry_date');
    return rows;
  }

  Future<void> removeCacheRow(String itemId) async {
    final db = await database;
    await db.delete('pantry_cache', where: 'id = ?', whereArgs: [itemId]);
  }

  Map<String, dynamic> _cacheRow(Map<String, dynamic> row) {
    return {
      'id': row['id'].toString(),
      'item_name': row['item_name'],
      'category': row['category'],
      'expiry_date': row['expiry_date'],
      'quantity': row['quantity'],
      'status': row['status'] ?? 'active',
      'sync_status': row['sync_status'] ?? 'synced',
      'image_url': row['image_url'],
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  // -- Pending write queue --------------------------------------------------

  Future<void> enqueueOp(
    String op,
    String itemId, {
    Map<String, dynamic>? payload,
  }) async {
    final db = await database;
    await db.insert('pending_ops', {
      'op': op,
      'item_id': itemId,
      'payload': payload == null ? null : jsonEncode(payload),
    });
  }

  Future<List<Map<String, dynamic>>> readPendingOps() async {
    final db = await database;
    return db.query('pending_ops', orderBy: 'seq');
  }

  Future<void> removePendingOp(int seq) async {
    final db = await database;
    await db.delete('pending_ops', where: 'seq = ?', whereArgs: [seq]);
  }

  Future<void> clearPendingOps() async {
    final db = await database;
    await db.delete('pending_ops');
  }
}
