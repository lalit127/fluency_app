import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../constants/app_constants.dart';

class CacheService {
  static CacheService? _instance;
  static Database? _db;

  CacheService._();

  static CacheService get instance {
    _instance ??= CacheService._();
    return _instance!;
  }

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConstants.dbName);
    return await openDatabase(
      path,
      version: AppConstants.dbVersion,
      onCreate: _createTables,
    );
  }

  Future<void> _createTables(Database db, int version) async {
    // Cached lesson content — main cost-saving table
    await db.execute('''
      CREATE TABLE ${AppConstants.tableCachedContent} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        cache_key TEXT UNIQUE NOT NULL,
        content TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        hit_count INTEGER DEFAULT 0
      )
    ''');

    // User progress tracking
    await db.execute('''
      CREATE TABLE ${AppConstants.tableProgress} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        lesson_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        completed INTEGER DEFAULT 0,
        score INTEGER DEFAULT 0,
        xp_earned INTEGER DEFAULT 0,
        attempts INTEGER DEFAULT 0,
        completed_at INTEGER,
        UNIQUE(lesson_id, user_id)
      )
    ''');

    // Conversation history for Nova AI
    await db.execute('''
      CREATE TABLE ${AppConstants.tableConversations} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        role TEXT NOT NULL,
        message TEXT NOT NULL,
        timestamp INTEGER NOT NULL
      )
    ''');
  }

  // ─── Cached Content ───────────────────────────────────────────────────────

  /// Build a deterministic cache key from user profile + lesson
  String buildCacheKey({
    required String lessonId,
    required String languageCode,
    required String englishLevel,
    required String occupation,
    String? userType,
  }) {
    // Normalize: same inputs always produce same key
    final parts = [
      lessonId,
      languageCode,
      englishLevel,
      occupation,
      userType ?? 'adult',
    ];
    return parts.join('_').toLowerCase().replaceAll(' ', '_');
  }

  /// Try to get cached content. Returns null if not found.
  Future<Map<String, dynamic>?> getCachedContent(String cacheKey) async {
    final db = await database;
    final results = await db.query(
      AppConstants.tableCachedContent,
      where: 'cache_key = ?',
      whereArgs: [cacheKey],
    );
    if (results.isEmpty) return null;

    // Increment hit count (tracks how much we save on API calls)
    await db.update(
      AppConstants.tableCachedContent,
      {'hit_count': (results.first['hit_count'] as int) + 1},
      where: 'cache_key = ?',
      whereArgs: [cacheKey],
    );

    return json.decode(results.first['content'] as String);
  }

  /// Store generated content in cache
  Future<void> setCachedContent(String cacheKey, Map<String, dynamic> content) async {
    final db = await database;
    await db.insert(
      AppConstants.tableCachedContent,
      {
        'cache_key': cacheKey,
        'content': json.encode(content),
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'hit_count': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Check if cached content exists (quick check without incrementing hit count)
  Future<bool> hasCachedContent(String cacheKey) async {
    final db = await database;
    final results = await db.query(
      AppConstants.tableCachedContent,
      columns: ['id'],
      where: 'cache_key = ?',
      whereArgs: [cacheKey],
    );
    return results.isNotEmpty;
  }

  // ─── Progress ─────────────────────────────────────────────────────────────

  Future<void> saveProgress({
    required String userId,
    required String lessonId,
    required int score,
    required int xpEarned,
    bool completed = false,
  }) async {
    final db = await database;
    final existing = await db.query(
      AppConstants.tableProgress,
      where: 'lesson_id = ? AND user_id = ?',
      whereArgs: [lessonId, userId],
    );

    if (existing.isEmpty) {
      await db.insert(AppConstants.tableProgress, {
        'lesson_id': lessonId,
        'user_id': userId,
        'completed': completed ? 1 : 0,
        'score': score,
        'xp_earned': xpEarned,
        'attempts': 1,
        'completed_at': completed ? DateTime.now().millisecondsSinceEpoch : null,
      });
    } else {
      final prev = existing.first;
      await db.update(
        AppConstants.tableProgress,
        {
          'completed': completed ? 1 : (prev['completed'] as int),
          'score': score > (prev['score'] as int) ? score : prev['score'],
          'xp_earned': xpEarned > (prev['xp_earned'] as int) ? xpEarned : prev['xp_earned'],
          'attempts': (prev['attempts'] as int) + 1,
          'completed_at': completed ? DateTime.now().millisecondsSinceEpoch : prev['completed_at'],
        },
        where: 'lesson_id = ? AND user_id = ?',
        whereArgs: [lessonId, userId],
      );
    }
  }

  Future<List<Map<String, dynamic>>> getUserProgress(String userId) async {
    final db = await database;
    return await db.query(
      AppConstants.tableProgress,
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<Map<String, dynamic>?> getLessonProgress(String userId, String lessonId) async {
    final db = await database;
    final results = await db.query(
      AppConstants.tableProgress,
      where: 'lesson_id = ? AND user_id = ?',
      whereArgs: [lessonId, userId],
    );
    return results.isEmpty ? null : results.first;
  }

  // ─── Conversations ────────────────────────────────────────────────────────

  Future<void> saveMessage({
    required String sessionId,
    required String userId,
    required String role,
    required String message,
  }) async {
    final db = await database;
    await db.insert(AppConstants.tableConversations, {
      'session_id': sessionId,
      'user_id': userId,
      'role': role,
      'message': message,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Map<String, dynamic>>> getConversationHistory(
      String sessionId) async {
    final db = await database;
    return await db.query(
      AppConstants.tableConversations,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'timestamp ASC',
    );
  }

  // ─── Cleanup ──────────────────────────────────────────────────────────────

  Future<void> clearOldConversations(String userId) async {
    final db = await database;
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    await db.delete(
      AppConstants.tableConversations,
      where: 'user_id = ? AND timestamp < ?',
      whereArgs: [userId, cutoff],
    );
  }
}
