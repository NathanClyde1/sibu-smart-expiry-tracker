import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite layer for offline pantry access.
///
/// Two tables, both scoped by household account (`owner_id` = auth user UUID):
///   * `pantry_cache` — the last known synced snapshot of one user's pantry,
///     read when the device is offline. Rows are never read across accounts.
///   * `pending_ops` — a FIFO queue of writes (insert/update/delete) made
///     while offline, replayed to Supabase ONLY when that same account signs
///     in and connectivity returns.
class PantryLocalDb {
  PantryLocalDb._();

  static final PantryLocalDb instance = PantryLocalDb._();

  static const _dbName = 'keep_clear.db';
  static const _dbVersion = 4;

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
            owner_id TEXT NOT NULL,
            item_name TEXT NOT NULL,
            category TEXT NOT NULL,
            expiry_date TEXT NOT NULL,
            purchase_date TEXT,
            storage_location TEXT,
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
            owner_id TEXT NOT NULL,
            op TEXT NOT NULL,
            item_id TEXT NOT NULL,
            payload TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE pantry_cache ADD COLUMN image_url TEXT',
          );
        }
        if (oldVersion < 4) {
          await db.execute('ALTER TABLE pantry_cache ADD COLUMN owner_id TEXT');
          await db.execute(
            'ALTER TABLE pantry_cache ADD COLUMN purchase_date TEXT',
          );
          await db.execute(
            'ALTER TABLE pantry_cache ADD COLUMN storage_location TEXT',
          );
          await db.execute('ALTER TABLE pending_ops ADD COLUMN owner_id TEXT');
          // Legacy rows pre-dating owner_id have NULL ownership: drop cached
          // snapshots (they can be re-fetched online) and never replay
          // unowned queued ops under a different household's account.
          await db.execute('DELETE FROM pantry_cache WHERE owner_id IS NULL');
        }
      },
    );
  }

  // -- Cache snapshot (per owner) --------------------------------------------

  Future<void> replaceCache(
    Iterable<Map<String, dynamic>> rows,
    String ownerId,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      // Keep THIS user's unsynced offline rows until their queued write has
      // been flushed, and never touch another household's cached rows.
      await txn.delete(
        'pantry_cache',
        where: "owner_id = ? AND sync_status != 'pending'",
        whereArgs: [ownerId],
      );
      for (final row in rows) {
        await txn.insert(
          'pantry_cache',
          _cacheRow(row, ownerId),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> upsertCacheRow(Map<String, dynamic> row, String ownerId) async {
    final db = await database;
    await db.insert(
      'pantry_cache',
      _cacheRow(row, ownerId),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> readCache(String ownerId) async {
    final db = await database;
    return db.query(
      'pantry_cache',
      where: 'owner_id = ?',
      whereArgs: [ownerId],
      orderBy: 'expiry_date',
    );
  }

  Future<void> removeCacheRow(String itemId, String ownerId) async {
    final db = await database;
    await db.delete(
      'pantry_cache',
      where: 'id = ? AND owner_id = ?',
      whereArgs: [itemId, ownerId],
    );
  }

  Map<String, dynamic> _cacheRow(Map<String, dynamic> row, String ownerId) {
    return {
      'id': row['id'].toString(),
      'owner_id': ownerId,
      'item_name': row['item_name'],
      'category': row['category'],
      'expiry_date': row['expiry_date'],
      'purchase_date': row['purchase_date'],
      'storage_location': row['storage_location'],
      'quantity': row['quantity'],
      'status': row['status'] ?? 'active',
      'sync_status': row['sync_status'] ?? 'synced',
      'image_url': row['image_url'],
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  // -- Pending write queue (per owner) ---------------------------------------

  Future<void> enqueueOp(
    String op,
    String itemId, {
    required String ownerId,
    Map<String, dynamic>? payload,
  }) async {
    final db = await database;
    await db.insert('pending_ops', {
      'owner_id': ownerId,
      'op': op,
      'item_id': itemId,
      'payload': payload == null ? null : jsonEncode(payload),
    });
  }

  /// Returns only [ownerId]'s queued writes — never another account's.
  Future<List<Map<String, dynamic>>> readPendingOps(String ownerId) async {
    final db = await database;
    return db.query(
      'pending_ops',
      where: 'owner_id = ?',
      whereArgs: [ownerId],
      orderBy: 'seq',
    );
  }

  Future<void> removePendingOp(int seq) async {
    final db = await database;
    await db.delete('pending_ops', where: 'seq = ?', whereArgs: [seq]);
  }

  Future<void> clearPendingOps(String ownerId) async {
    final db = await database;
    await db.delete('pending_ops', where: 'owner_id = ?', whereArgs: [ownerId]);
  }
}
