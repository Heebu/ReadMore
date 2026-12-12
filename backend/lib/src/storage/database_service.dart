import 'dart:convert';
import 'dart:io';
import 'package:news_models/news_models.dart';
import 'package:sqlite3/sqlite3.dart';

/// Persistent SQLite storage layer backing users, preferences, saved articles,
/// interaction telemetry, comments, ads, and password reset tokens.
class DatabaseService {
  final Database db;

  DatabaseService._(this.db) {
    _migrate();
  }

  /// Opens a persistent file-backed SQLite database (defaults to data/readmore.db).
  factory DatabaseService.open({String? dbPath}) {
    final resolvedPath = dbPath ??
        Platform.environment['READMORE_DB_PATH'] ??
        '${Directory.current.path}${Platform.pathSeparator}data${Platform.pathSeparator}readmore.db';
    final file = File(resolvedPath);
    if (!file.parent.existsSync()) {
      file.parent.createSync(recursive: true);
    }
    return DatabaseService._(sqlite3.open(resolvedPath));
  }

  /// Opens an isolated in-memory SQLite database for tests.
  factory DatabaseService.inMemory() {
    return DatabaseService._(sqlite3.openInMemory());
  }

  void _migrate() {
    db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id TEXT PRIMARY KEY,
        email TEXT UNIQUE NOT NULL,
        password_hash TEXT,
        display_name TEXT NOT NULL,
        avatar_url TEXT,
        role TEXT NOT NULL DEFAULT 'user',
        created_at TEXT NOT NULL,
        preferences_json TEXT NOT NULL,
        subscription_tier TEXT NOT NULL DEFAULT 'free',
        ad_free_enabled INTEGER NOT NULL DEFAULT 0,
        reading_streak_days INTEGER NOT NULL DEFAULT 1,
        articles_read_count INTEGER NOT NULL DEFAULT 0,
        last_active_date TEXT
      );

      CREATE TABLE IF NOT EXISTS saved_articles (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        article_id TEXT NOT NULL,
        is_read_later INTEGER NOT NULL DEFAULT 0,
        saved_at TEXT NOT NULL,
        UNIQUE(user_id, article_id, is_read_later)
      );

      CREATE TABLE IF NOT EXISTS user_interactions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        article_id TEXT NOT NULL,
        type TEXT NOT NULL,
        dwell_time_seconds INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      );

      CREATE TABLE IF NOT EXISTS article_comments (
        id TEXT PRIMARY KEY,
        article_id TEXT NOT NULL,
        author TEXT NOT NULL,
        avatar_url TEXT NOT NULL,
        text TEXT NOT NULL,
        time_ago TEXT NOT NULL,
        created_at TEXT NOT NULL,
        likes INTEGER NOT NULL DEFAULT 0
      );

      CREATE TABLE IF NOT EXISTS sponsored_ads (
        id TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        impressions INTEGER NOT NULL DEFAULT 0,
        clicks INTEGER NOT NULL DEFAULT 0
      );

      CREATE TABLE IF NOT EXISTS password_reset_tokens (
        token TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        expires_at TEXT NOT NULL
      );

      -- One active reset per user; the code is stored hashed and guesses are counted.
      CREATE TABLE IF NOT EXISTS password_resets (
        user_id TEXT PRIMARY KEY,
        code_hash TEXT NOT NULL,
        expires_at TEXT NOT NULL,
        attempts INTEGER NOT NULL DEFAULT 0
      );

      -- Ingested articles survive restarts.
      CREATE TABLE IF NOT EXISTS articles (
        id TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        published_at TEXT NOT NULL,
        ingested_at TEXT NOT NULL
      );
      CREATE INDEX IF NOT EXISTS idx_articles_published ON articles(published_at);

      -- Comment likes are per reader, not a single shared flag.
      CREATE TABLE IF NOT EXISTS comment_likes (
        comment_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        PRIMARY KEY (comment_id, user_id)
      );

      -- One report per reader per comment.
      CREATE TABLE IF NOT EXISTS comment_reports (
        comment_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        reason TEXT NOT NULL,
        created_at TEXT NOT NULL,
        PRIMARY KEY (comment_id, user_id)
      );

      -- Notification read state per reader.
      CREATE TABLE IF NOT EXISTS notification_reads (
        user_id TEXT NOT NULL,
        notification_id TEXT NOT NULL,
        PRIMARY KEY (user_id, notification_id)
      );
    ''');

    _addColumnIfMissing('users', 'token_version', 'INTEGER NOT NULL DEFAULT 0');
    _addColumnIfMissing('article_comments', 'user_id', 'TEXT');
    _addColumnIfMissing('article_comments', 'hidden', 'INTEGER NOT NULL DEFAULT 0');
    _addColumnIfMissing('sponsored_ads', 'review_status', 'TEXT');
    _addColumnIfMissing('sponsored_ads', 'submitted_by', 'TEXT');
    // Plain-text reset codes from older builds are no longer valid.
    db.execute('DELETE FROM password_reset_tokens');
  }

  void _addColumnIfMissing(String table, String column, String definition) {
    final cols = db.select('PRAGMA table_info($table)');
    if (cols.any((c) => c['name'] == column)) return;
    db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  // =========================================================================
  // USERS & AUTH PERSISTENCE
  // =========================================================================

  ({User user, String? passwordHash, String? lastActiveDate, int tokenVersion})? getUserRecordByEmail(String email) {
    final rows = db.select(
      'SELECT * FROM users WHERE LOWER(email) = LOWER(?) LIMIT 1',
      [email.trim()],
    );
    if (rows.isEmpty) return null;
    return _rowToUserRecord(rows.first);
  }

  ({User user, String? passwordHash, String? lastActiveDate, int tokenVersion})? getUserRecordById(String userId) {
    final rows = db.select('SELECT * FROM users WHERE id = ? LIMIT 1', [userId]);
    if (rows.isEmpty) return null;
    return _rowToUserRecord(rows.first);
  }

  void upsertUser(User user, {String? passwordHash, String? lastActiveDate}) {
    final existing = getUserRecordById(user.id);
    final effectiveHash = passwordHash ?? existing?.passwordHash;
    final effectiveDate = lastActiveDate ?? existing?.lastActiveDate;

    db.execute(
      '''
      INSERT INTO users (
        id, email, password_hash, display_name, avatar_url, role, created_at,
        preferences_json, subscription_tier, ad_free_enabled,
        reading_streak_days, articles_read_count, last_active_date
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        email = excluded.email,
        password_hash = COALESCE(excluded.password_hash, users.password_hash),
        display_name = excluded.display_name,
        avatar_url = excluded.avatar_url,
        role = excluded.role,
        preferences_json = excluded.preferences_json,
        subscription_tier = excluded.subscription_tier,
        ad_free_enabled = excluded.ad_free_enabled,
        reading_streak_days = excluded.reading_streak_days,
        articles_read_count = excluded.articles_read_count,
        last_active_date = COALESCE(excluded.last_active_date, users.last_active_date)
      ''',
      [
        user.id,
        user.email.trim().toLowerCase(),
        effectiveHash,
        user.displayName,
        user.avatarUrl,
        user.role,
        user.createdAt.toIso8601String(),
        jsonEncode(user.preferences.toJson()),
        user.subscriptionTier,
        user.adFreeEnabled ? 1 : 0,
        user.readingStreakDays,
        user.articlesReadCount,
        effectiveDate,
      ],
    );
  }

  /// Sets a new password hash and invalidates every token issued before it.
  void updatePasswordHash(String userId, String passwordHash) {
    db.execute(
      'UPDATE users SET password_hash = ?, token_version = token_version + 1 WHERE id = ?',
      [passwordHash, userId],
    );
  }

  /// Rehashes a password in place (e.g. legacy hash upgrade) without signing
  /// the user out.
  void rehashPassword(String userId, String passwordHash) {
    db.execute('UPDATE users SET password_hash = ? WHERE id = ?', [passwordHash, userId]);
  }

  /// Stores the (hashed) reset code for [userId], replacing any earlier one.
  void saveResetCode(String userId, String codeHash, DateTime expiresAt) {
    db.execute(
      '''
      INSERT INTO password_resets (user_id, code_hash, expires_at, attempts)
      VALUES (?, ?, ?, 0)
      ON CONFLICT(user_id) DO UPDATE SET
        code_hash = excluded.code_hash,
        expires_at = excluded.expires_at,
        attempts = 0
      ''',
      [userId, codeHash, expiresAt.toUtc().toIso8601String()],
    );
  }

  ({String codeHash, DateTime expiresAt, int attempts})? getResetCode(String userId) {
    final rows = db.select(
      'SELECT code_hash, expires_at, attempts FROM password_resets WHERE user_id = ? LIMIT 1',
      [userId],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return (
      codeHash: r['code_hash'] as String,
      expiresAt: DateTime.parse(r['expires_at'] as String),
      attempts: r['attempts'] as int? ?? 0,
    );
  }

  void incrementResetAttempts(String userId) {
    db.execute('UPDATE password_resets SET attempts = attempts + 1 WHERE user_id = ?', [userId]);
  }

  void deleteResetCode(String userId) {
    db.execute('DELETE FROM password_resets WHERE user_id = ?', [userId]);
  }

  ({User user, String? passwordHash, String? lastActiveDate, int tokenVersion}) _rowToUserRecord(Row row) {
    final prefsMap = jsonDecode(row['preferences_json'] as String) as Map<String, dynamic>;
    final user = User(
      id: row['id'] as String,
      email: row['email'] as String,
      displayName: row['display_name'] as String,
      avatarUrl: row['avatar_url'] as String?,
      role: row['role'] as String? ?? 'user',
      createdAt: DateTime.parse(row['created_at'] as String),
      preferences: UserPreferences.fromJson(prefsMap),
      subscriptionTier: row['subscription_tier'] as String? ?? 'free',
      adFreeEnabled: (row['ad_free_enabled'] as int? ?? 0) == 1,
      readingStreakDays: row['reading_streak_days'] as int? ?? 1,
      articlesReadCount: row['articles_read_count'] as int? ?? 0,
    );
    return (
      user: user,
      passwordHash: row['password_hash'] as String?,
      lastActiveDate: row['last_active_date'] as String?,
      tokenVersion: row['token_version'] as int? ?? 0,
    );
  }

  // =========================================================================
  // SAVED ARTICLES & TELEMETRY
  // =========================================================================

  void upsertSavedArticle(SavedArticleItem item) {
    db.execute(
      '''
      INSERT OR IGNORE INTO saved_articles (id, user_id, article_id, is_read_later, saved_at)
      VALUES (?, ?, ?, ?, ?)
      ''',
      [
        item.id,
        item.userId,
        item.articleId,
        item.isReadLater ? 1 : 0,
        item.savedAt.toIso8601String(),
      ],
    );
  }

  bool deleteSavedArticle({
    required String userId,
    required String articleId,
    required bool isReadLater,
  }) {
    db.execute(
      'DELETE FROM saved_articles WHERE user_id = ? AND article_id = ? AND is_read_later = ?',
      [userId, articleId, isReadLater ? 1 : 0],
    );
    return db.updatedRows > 0;
  }

  List<SavedArticleItem> getSavedArticles(String userId, {required bool isReadLater}) {
    final rows = db.select(
      'SELECT * FROM saved_articles WHERE user_id = ? AND is_read_later = ? ORDER BY saved_at DESC',
      [userId, isReadLater ? 1 : 0],
    );
    return rows
        .map(
          (r) => SavedArticleItem(
            id: r['id'] as String,
            userId: r['user_id'] as String,
            articleId: r['article_id'] as String,
            isReadLater: (r['is_read_later'] as int? ?? 0) == 1,
            savedAt: DateTime.parse(r['saved_at'] as String),
          ),
        )
        .toList();
  }

  void insertInteraction(UserInteraction interaction) {
    db.execute(
      '''
      INSERT INTO user_interactions (id, user_id, article_id, type, dwell_time_seconds, created_at)
      VALUES (?, ?, ?, ?, ?, ?)
      ''',
      [
        interaction.id,
        interaction.userId,
        interaction.articleId,
        interaction.type.name,
        interaction.dwellTimeSeconds,
        interaction.createdAt.toIso8601String(),
      ],
    );
  }

  List<UserInteraction> getInteractions(String userId) {
    final rows = db.select(
      'SELECT * FROM user_interactions WHERE user_id = ? ORDER BY created_at DESC LIMIT 200',
      [userId],
    );
    return rows
        .map(
          (r) => UserInteraction(
            id: r['id'] as String,
            userId: r['user_id'] as String,
            articleId: r['article_id'] as String,
            type: InteractionType.values.firstWhere(
              (t) => t.name == r['type'],
              orElse: () => InteractionType.click,
            ),
            dwellTimeSeconds: r['dwell_time_seconds'] as int? ?? 0,
            createdAt: DateTime.parse(r['created_at'] as String),
          ),
        )
        .toList();
  }

  // =========================================================================
  // COMMENTS & ADS PERSISTENCE
  // =========================================================================

  void insertComment(ArticleComment comment, {String? userId}) {
    db.execute(
      '''
      INSERT OR REPLACE INTO article_comments (id, article_id, author, avatar_url, text, time_ago, created_at, likes, user_id)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        comment.id,
        comment.articleId,
        comment.author,
        comment.avatarUrl,
        comment.text,
        comment.timeAgo,
        comment.createdAt.toIso8601String(),
        comment.likes,
        userId,
      ],
    );
  }

  List<ArticleComment> getComments(String articleId) {
    final rows = db.select(
      'SELECT * FROM article_comments WHERE article_id = ? ORDER BY created_at DESC',
      [articleId],
    );
    return rows
        .map(
          (r) => ArticleComment(
            id: r['id'] as String,
            articleId: r['article_id'] as String,
            author: r['author'] as String,
            avatarUrl: r['avatar_url'] as String,
            text: r['text'] as String,
            timeAgo: r['time_ago'] as String,
            createdAt: DateTime.parse(r['created_at'] as String),
            likes: r['likes'] as int? ?? 0,
          ),
        )
        .toList();
  }

  /// Owner and moderation state of an article's comments.
  Map<String, ({String? userId, bool hidden})> getCommentMeta(String articleId) {
    final rows = db.select(
      'SELECT id, user_id, hidden FROM article_comments WHERE article_id = ?',
      [articleId],
    );
    return {
      for (final r in rows)
        r['id'] as String: (userId: r['user_id'] as String?, hidden: (r['hidden'] as int? ?? 0) != 0),
    };
  }

  /// Article a comment belongs to, or null if it does not exist.
  String? getCommentArticleId(String commentId) {
    final rows = db.select('SELECT article_id FROM article_comments WHERE id = ?', [commentId]);
    return rows.isEmpty ? null : rows.first['article_id'] as String;
  }

  void setCommentHidden(String commentId, {required bool hidden}) {
    db.execute('UPDATE article_comments SET hidden = ? WHERE id = ?', [if (hidden) 1 else 0, commentId]);
    if (!hidden) db.execute('DELETE FROM comment_reports WHERE comment_id = ?', [commentId]);
  }

  void deleteComment(String commentId) {
    db.execute('DELETE FROM article_comments WHERE id = ?', [commentId]);
    db.execute('DELETE FROM comment_likes WHERE comment_id = ?', [commentId]);
    db.execute('DELETE FROM comment_reports WHERE comment_id = ?', [commentId]);
  }

  /// Records a report; returns how many different readers have reported it.
  int addCommentReport(String commentId, String userId, String reason) {
    db.execute(
      'INSERT OR IGNORE INTO comment_reports (comment_id, user_id, reason, created_at) VALUES (?, ?, ?, ?)',
      [commentId, userId, reason, DateTime.now().toUtc().toIso8601String()],
    );
    final rows = db.select('SELECT COUNT(*) AS cnt FROM comment_reports WHERE comment_id = ?', [commentId]);
    return rows.first['cnt'] as int;
  }

  /// Comments with open reports or hidden by moderation, most reported first.
  List<Map<String, Object?>> listModerationQueue({int limit = 100}) {
    final rows = db.select(
      '''
      SELECT c.id, c.article_id, c.author, c.text, c.created_at, c.hidden, c.user_id,
             COUNT(r.user_id) AS reports, GROUP_CONCAT(DISTINCT r.reason) AS reasons
      FROM article_comments c
      LEFT JOIN comment_reports r ON r.comment_id = c.id
      GROUP BY c.id
      HAVING reports > 0 OR c.hidden = 1
      ORDER BY reports DESC, c.created_at DESC
      LIMIT ?
      ''',
      [limit],
    );
    return [
      for (final r in rows)
        {
          'id': r['id'],
          'articleId': r['article_id'],
          'author': r['author'],
          'userId': r['user_id'],
          'text': r['text'],
          'createdAt': r['created_at'],
          'hidden': (r['hidden'] as int? ?? 0) != 0,
          'reports': r['reports'],
          'reasons': ((r['reasons'] as String?) ?? '').split(',').where((s) => s.isNotEmpty).toList(),
        },
    ];
  }

  Set<String> getReadNotificationIds(String userId) => db
      .select('SELECT notification_id FROM notification_reads WHERE user_id = ?', [userId])
      .map((r) => r['notification_id'] as String)
      .toSet();

  void markNotificationsRead(String userId, Iterable<String> ids) {
    final stmt = db.prepare('INSERT OR IGNORE INTO notification_reads (user_id, notification_id) VALUES (?, ?)');
    try {
      db.execute('BEGIN');
      for (final id in ids) {
        stmt.execute([userId, id]);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    } finally {
      stmt.dispose();
    }
  }

  void updateCommentLikes(String commentId, int likes) {
    db.execute('UPDATE article_comments SET likes = ? WHERE id = ?', [likes, commentId]);
  }

  /// Toggles [userId]'s like on [commentId]; returns whether it is now liked.
  bool toggleCommentLike(String commentId, String userId) {
    db.execute(
      'DELETE FROM comment_likes WHERE comment_id = ? AND user_id = ?',
      [commentId, userId],
    );
    if (db.updatedRows > 0) return false;
    db.execute(
      'INSERT INTO comment_likes (comment_id, user_id) VALUES (?, ?)',
      [commentId, userId],
    );
    return true;
  }

  Set<String> getLikedCommentIds(String userId, Iterable<String> commentIds) {
    final ids = commentIds.toList();
    if (ids.isEmpty) return {};
    final placeholders = List.filled(ids.length, '?').join(',');
    final rows = db.select(
      'SELECT comment_id FROM comment_likes WHERE user_id = ? AND comment_id IN ($placeholders)',
      [userId, ...ids],
    );
    return rows.map((r) => r['comment_id'] as String).toSet();
  }

  int countCommentLikes(String commentId) {
    final rows = db.select(
      'SELECT COUNT(*) AS cnt FROM comment_likes WHERE comment_id = ?',
      [commentId],
    );
    return rows.first['cnt'] as int? ?? 0;
  }

  // =========================================================================
  // ARTICLES
  // =========================================================================

  void upsertArticles(Iterable<Article> articles) {
    final now = DateTime.now().toUtc().toIso8601String();
    final stmt = db.prepare(
      '''
      INSERT INTO articles (id, payload_json, published_at, ingested_at)
      VALUES (?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        payload_json = excluded.payload_json,
        published_at = excluded.published_at
      ''',
    );
    try {
      db.execute('BEGIN');
      for (final a in articles) {
        stmt.execute([
          a.id,
          jsonEncode(a.toJson()),
          a.publishedAt.toUtc().toIso8601String(),
          now,
        ]);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    } finally {
      stmt.dispose();
    }
  }

  List<Article> loadArticles() {
    final rows = db.select('SELECT payload_json FROM articles ORDER BY published_at DESC');
    final result = <Article>[];
    for (final r in rows) {
      try {
        result.add(
          Article.fromJson(jsonDecode(r['payload_json'] as String) as Map<String, dynamic>),
        );
      } catch (_) {
        // Skip rows written by an incompatible model version.
      }
    }
    return result;
  }

  void deleteArticles(Iterable<String> ids) {
    final list = ids.toList();
    for (var i = 0; i < list.length; i += 500) {
      final chunk = list.sublist(i, (i + 500).clamp(0, list.length));
      final placeholders = List.filled(chunk.length, '?').join(',');
      db.execute('DELETE FROM articles WHERE id IN ($placeholders)', chunk);
    }
  }

  /// Article IDs any reader has bookmarked or queued; these are never pruned.
  Set<String> getAllSavedArticleIds() {
    final rows = db.select('SELECT DISTINCT article_id FROM saved_articles');
    return rows.map((r) => r['article_id'] as String).toSet();
  }

  int getCommentCount() {
    final rows = db.select('SELECT COUNT(*) AS cnt FROM article_comments');
    return rows.first['cnt'] as int? ?? 0;
  }

  void upsertAd(SponsoredAd ad) {
    db.execute(
      '''
      INSERT INTO sponsored_ads (id, payload_json, impressions, clicks)
      VALUES (?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        payload_json = excluded.payload_json,
        impressions = excluded.impressions,
        clicks = excluded.clicks
      ''',
      [ad.id, jsonEncode(ad.toJson()), ad.impressions, ad.clicks],
    );
  }

  void setAdReview(String adId, String status, {String? submittedBy}) {
    db.execute(
      'UPDATE sponsored_ads SET review_status = ?, submitted_by = COALESCE(?, submitted_by) WHERE id = ?',
      [status, submittedBy, adId],
    );
  }

  Map<String, ({String? status, String? submittedBy})> getAdReviews() => {
        for (final r in db.select('SELECT id, review_status, submitted_by FROM sponsored_ads'))
          r['id'] as String: (status: r['review_status'] as String?, submittedBy: r['submitted_by'] as String?),
      };

  List<SponsoredAd> getAds() {
    final rows = db.select('SELECT payload_json, impressions, clicks FROM sponsored_ads');
    return rows.map((r) {
      final ad = SponsoredAd.fromJson(jsonDecode(r['payload_json'] as String) as Map<String, dynamic>);
      return ad.copyWith(
        impressions: r['impressions'] as int? ?? ad.impressions,
        clicks: r['clicks'] as int? ?? ad.clicks,
      );
    }).toList();
  }

  void dispose() => db.dispose();
}
