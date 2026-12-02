// STAGE 4: the real database. Same class name and same methods as the
// in-memory version, but the data now lives in a SQLite file on the phone.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// The one database object used by every screen (set in main()).
late final AppDatabase db;

class AppDatabase {
  AppDatabase._(this._db);

  final Database _db;

  /// Opens (and creates if missing) styles.db in the app's private folder.
  /// Tests pass [inMemoryDatabasePath] so nothing is written to disk.
  static Future<AppDatabase> open([String? path]) async {
    path ??= join(await getDatabasesPath(), 'styles.db');
    final database = await openDatabase(
      path,
      version: 1,
      // SQLite ignores FOREIGN KEY rules unless this is switched on.
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await db.execute('''
             CREATE TABLE users(
               id            INTEGER PRIMARY KEY AUTOINCREMENT,
               email         TEXT NOT NULL UNIQUE,
               password_hash TEXT NOT NULL,
               salt          TEXT NOT NULL,
               aesthetic     TEXT,
               created_at    TEXT NOT NULL
             )''');
        await db.execute('''
             CREATE TABLE outfits(
               id         INTEGER PRIMARY KEY AUTOINCREMENT,
               user_id    INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
               category   TEXT NOT NULL,
               title      TEXT NOT NULL,
               notes      TEXT NOT NULL DEFAULT '',
               image      BLOB NOT NULL,
               created_at TEXT NOT NULL
             )''');
        await db.execute(
          'CREATE INDEX idx_outfits_user ON outfits(user_id, category)',
        );
      },
    );
    return AppDatabase._(database);
  }

  Future<void> close() => _db.close();

  // ---------- passwords ----------

  static String _newSalt() {
    final r = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  /// Salt + 10,000 rounds of SHA-256. The password itself is never stored.
  static String _hash(String password, String salt) {
    List<int> bytes = utf8.encode('$salt:$password');
    for (var i = 0; i < 10000; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64Encode(bytes);
  }

  /// Compares two strings in constant time.
  static bool _same(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  // ---------- users ----------

  /// Creates an account. Throws [AuthException] with a readable message.
  Future<User> register(String email, String password) async {
    email = email.trim().toLowerCase();
    if (!_emailRe.hasMatch(email)) {
      throw AuthException('Please enter a valid email.');
    }
    if (password.length < 6) {
      throw AuthException('Password must be at least 6 characters.');
    }
    final exists = await _db.query(
      'users',
      columns: ['id'],
      where: 'email = ?',
      whereArgs: [email],
    );
    if (exists.isNotEmpty) {
      throw AuthException('That email is already registered.');
    }
    final salt = _newSalt();
    final id = await _db.insert('users', {
      'email': email,
      'password_hash': _hash(password, salt),
      'salt': salt,
      'aesthetic': null,
      'created_at': DateTime.now().toIso8601String(),
    });
    return User(id, email, null);
  }

  /// Returns the user if email + password are correct.
  Future<User> login(String email, String password) async {
    email = email.trim().toLowerCase();
    final rows = await _db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
      limit: 1,
    );
    if (rows.isEmpty) throw AuthException('Wrong email or password.');
    final row = rows.first;
    final hash = _hash(password, row['salt'] as String);
    if (!_same(hash, row['password_hash'] as String)) {
      throw AuthException('Wrong email or password.');
    }
    return User(row['id'] as int, email, row['aesthetic'] as String?);
  }

  Future<void> setAesthetic(int userId, String aestheticId) async {
    if (aestheticById(aestheticId) == null) {
      throw ArgumentError('Unknown aesthetic $aestheticId');
    }
    await _db.update(
      'users',
      {'aesthetic': aestheticId},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  // ---------- outfits ----------

  Future<int> addOutfit({
    required int userId,
    required String category,
    required String title,
    String notes = '',
    required Uint8List image,
  }) {
    return _db.insert('outfits', {
      'user_id': userId,
      'category': category,
      'title': title.trim().isEmpty ? 'Untitled fit' : title.trim(),
      'notes': notes.trim(),
      'image': image, // the photo is stored as a BLOB
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// Outfits of one user, newest first. [category] null = all categories.
  Future<List<Outfit>> outfits(int userId, {String? category}) async {
    final rows = await _db.query(
      'outfits',
      where: category == null ? 'user_id = ?' : 'user_id = ? AND category = ?',
      whereArgs: category == null ? [userId] : [userId, category],
      orderBy: 'id DESC',
    );
    return rows
        .map(
          (r) => Outfit(
            id: r['id'] as int,
            userId: r['user_id'] as int,
            category: r['category'] as String,
            title: r['title'] as String,
            notes: r['notes'] as String,
            image: r['image'] as Uint8List,
            createdAt: r['created_at'] as String,
          ),
        )
        .toList();
  }

  /// Deletes an outfit only if it belongs to [userId].
  Future<void> deleteOutfit(int userId, int outfitId) => _db.delete(
    'outfits',
    where: 'id = ? AND user_id = ?',
    whereArgs: [outfitId, userId],
  );
}
