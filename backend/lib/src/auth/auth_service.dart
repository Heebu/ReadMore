import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:news_models/news_models.dart';
import '../storage/database_service.dart';

/// A user-facing authentication failure. [statusCode] is the HTTP status the
/// route should answer with.
class AuthException implements Exception {
  AuthException(this.message, {this.statusCode = 400});
  final String message;
  final int statusCode;
  @override
  String toString() => message;
}

/// Authentication, SQLite user persistence, Google ID token verification,
/// password reset, and JWT service.
class AuthService {
  AuthService({
    String? jwtSecret,
    this.googleClientId,
    this.allowDemoGoogleLogin = false,
    bool seedDemoUser = false,
    this.passwordIterations = defaultPasswordIterations,
    this.tokenDuration = const Duration(days: 7),
    DatabaseService? db,
    http.Client? httpClient,
  })  : jwtSecret = jwtSecret ?? _testOnlySecret,
        _db = db ?? DatabaseService.inMemory(),
        _httpClient = httpClient ?? http.Client() {
    if (seedDemoUser) _seedDemoUser();
  }

  /// PBKDF2-HMAC-SHA256 work factor. Hashing runs on a background isolate so
  /// it never blocks request handling.
  static const int defaultPasswordIterations = 210000;
  static const int minPasswordLength = 8;
  static const int maxResetAttempts = 5;
  static const Duration resetCodeLifetime = Duration(minutes: 15);
  static const demoEmail = 'demo@readmore.com';
  static const demoPassword = 'Password123!';
  static const _testOnlySecret = 'readmore-development-only-secret-do-not-use-in-production';

  final String jwtSecret;
  final String? googleClientId;

  /// Development only: allow Google sign-in without an ID token so the demo
  /// button works when no OAuth client is configured.
  final bool allowDemoGoogleLogin;
  final int passwordIterations;
  final Duration tokenDuration;
  final DatabaseService _db;
  final http.Client _httpClient;

  void _seedDemoUser() {
    if (_db.getUserRecordByEmail(demoEmail) != null) return;
    // Seeded synchronously with a low work factor; it is a public demo account.
    final salt = _generateRandomSalt();
    final hash = _pbkdf2(demoPassword, salt, 1000);
    final user = _newUser(email: demoEmail, displayName: 'News Reader');
    _db.upsertUser(user, passwordHash: _encodeHash(1000, salt, hash), lastActiveDate: _todayUtcString());
  }

  // ---------------------------------------------------------------------------
  // Registration & login
  // ---------------------------------------------------------------------------

  Future<User> register({
    required String email,
    required String password,
    required String displayName,
    String? avatarUrl,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw AuthException('Please provide a valid email address.');
    }
    _validateNewPassword(password);
    if (_db.getUserRecordByEmail(normalizedEmail) != null) {
      throw AuthException('An account with this email already exists.', statusCode: 409);
    }

    final passwordHash = await _hashPasswordAsync(password);
    final trimmedName = displayName.trim();
    final user = _newUser(
      email: normalizedEmail,
      displayName: trimmedName.isNotEmpty
          ? (trimmedName.length > 60 ? trimmedName.substring(0, 60) : trimmedName)
          : normalizedEmail.split('@').first,
      avatarUrl: _safeHttpsUrl(avatarUrl),
    );
    _db.upsertUser(user, passwordHash: passwordHash, lastActiveDate: _todayUtcString());
    return user;
  }

  Future<({User user, String token})> login({
    required String email,
    required String password,
  }) async {
    final record = _db.getUserRecordByEmail(email.trim().toLowerCase());
    final stored = record?.passwordHash;
    // Always do the work so response timing does not reveal whether the
    // account exists.
    final ok = await _verifyPasswordAsync(password, stored ?? _dummyHash);
    if (record == null || stored == null || !ok) {
      throw AuthException('Invalid email or password.', statusCode: 401);
    }

    if (_needsRehash(stored)) {
      _db.rehashPassword(record.user.id, await _hashPasswordAsync(password));
    }

    final updatedUser = _touchDailyStreak(record.user, record.lastActiveDate);
    return (user: updatedUser, token: generateToken(updatedUser));
  }

  // ---------------------------------------------------------------------------
  // Google sign-in
  // ---------------------------------------------------------------------------

  /// Signs in with a Google Identity Services ID token. The token is verified
  /// with Google and must be issued for [googleClientId].
  Future<({User user, String token, bool verifiedByGoogle})> verifyAndLoginWithGoogle({
    String? idToken,
    String? email,
    String? displayName,
    String? avatarUrl,
  }) async {
    final token = idToken?.trim() ?? '';

    if (token.isEmpty) {
      if (!allowDemoGoogleLogin) {
        throw AuthException('A Google ID token is required.', statusCode: 401);
      }
      // Development demo only: no Google client configured.
      final result = loginOrRegisterOAuth(
        email: (email?.trim().isNotEmpty ?? false) ? email!.trim() : 'alex.rivera@readmore.org',
        displayName: (displayName?.trim().isNotEmpty ?? false) ? displayName!.trim() : 'Alex Rivera',
        avatarUrl: _safeHttpsUrl(avatarUrl),
      );
      return (user: result.user, token: result.token, verifiedByGoogle: false);
    }

    final clientId = googleClientId;
    if (clientId == null || clientId.isEmpty) {
      throw AuthException('Google sign-in is not configured on this server.', statusCode: 503);
    }

    final uri = Uri.https('oauth2.googleapis.com', '/tokeninfo', {'id_token': token});
    final http.Response resp;
    try {
      resp = await _httpClient.get(uri).timeout(const Duration(seconds: 5));
    } catch (_) {
      throw AuthException('Could not reach Google to verify sign-in.', statusCode: 503);
    }
    if (resp.statusCode != 200) {
      throw AuthException('Google ID token verification failed.', statusCode: 401);
    }
    final claims = jsonDecode(resp.body) as Map<String, dynamic>;
    if (claims['aud'] != clientId) {
      throw AuthException('Google token was not issued for this app.', statusCode: 401);
    }
    final iss = claims['iss'];
    if (iss != 'accounts.google.com' && iss != 'https://accounts.google.com') {
      throw AuthException('Google token issuer is invalid.', statusCode: 401);
    }
    final exp = int.tryParse('${claims['exp']}');
    if (exp == null || DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000 >= exp) {
      throw AuthException('Google token has expired.', statusCode: 401);
    }
    if (claims['email_verified'] != 'true' && claims['email_verified'] != true) {
      throw AuthException('Google account email is not verified.', statusCode: 401);
    }
    final verifiedEmail = (claims['email'] as String?)?.trim();
    if (verifiedEmail == null || verifiedEmail.isEmpty) {
      throw AuthException('Google token has no email address.', statusCode: 401);
    }

    final result = loginOrRegisterOAuth(
      email: verifiedEmail,
      displayName: claims['name'] as String? ?? claims['given_name'] as String? ?? '',
      avatarUrl: _safeHttpsUrl(claims['picture'] as String?),
    );
    return (user: result.user, token: result.token, verifiedByGoogle: true);
  }

  /// Signs in or registers a reader whose identity was already verified by an
  /// OAuth provider. Never call this with an unverified email.
  ({User user, String token}) loginOrRegisterOAuth({
    required String email,
    required String displayName,
    String? avatarUrl,
  }) {
    final normalizedEmail = email.trim().toLowerCase();
    final existing = _db.getUserRecordByEmail(normalizedEmail);
    User user;
    if (existing == null) {
      user = _newUser(
        email: normalizedEmail,
        displayName: displayName.trim().isNotEmpty ? displayName.trim() : 'Google Reader',
        avatarUrl: avatarUrl,
        idPrefix: 'usr_oauth',
      );
      _db.upsertUser(user, lastActiveDate: _todayUtcString());
    } else {
      user = _touchDailyStreak(existing.user, existing.lastActiveDate);
      if (avatarUrl != null && user.avatarUrl != avatarUrl) {
        user = updateUser(user.copyWith(avatarUrl: avatarUrl));
      }
    }
    return (user: user, token: generateToken(user));
  }

  // ---------------------------------------------------------------------------
  // Password reset & change
  // ---------------------------------------------------------------------------

  /// Issues a 6-digit reset code valid for 15 minutes, replacing any earlier
  /// code. Returns `null` when no account exists — callers must answer the
  /// same way in both cases so accounts cannot be discovered.
  String? requestPasswordReset(String email) {
    final record = _db.getUserRecordByEmail(email.trim().toLowerCase());
    if (record == null) return null;
    final code = (100000 + Random.secure().nextInt(900000)).toString();
    _db.saveResetCode(
      record.user.id,
      _hashResetCode(record.user.id, code),
      DateTime.now().toUtc().add(resetCodeLifetime),
    );
    return code;
  }

  /// Consumes a reset code for [email]. Each account allows
  /// [maxResetAttempts] wrong guesses before the code is revoked.
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    _validateNewPassword(newPassword);
    final invalid = AuthException('Invalid or expired password reset code.');

    final record = _db.getUserRecordByEmail(email.trim().toLowerCase());
    if (record == null) throw invalid;
    final userId = record.user.id;
    final reset = _db.getResetCode(userId);
    if (reset == null) throw invalid;

    if (DateTime.now().toUtc().isAfter(reset.expiresAt) || reset.attempts >= maxResetAttempts) {
      _db.deleteResetCode(userId);
      throw invalid;
    }
    if (!_constantTimeEquals(_hashResetCode(userId, code.trim()), reset.codeHash)) {
      _db.incrementResetAttempts(userId);
      if (reset.attempts + 1 >= maxResetAttempts) _db.deleteResetCode(userId);
      throw invalid;
    }

    _db.deleteResetCode(userId);
    _db.updatePasswordHash(userId, await _hashPasswordAsync(newPassword));
  }

  Future<void> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    _validateNewPassword(newPassword);
    final record = _db.getUserRecordById(userId);
    if (record == null) throw AuthException('User not found.', statusCode: 404);
    final stored = record.passwordHash;
    // Accounts created through Google have no password yet and may set one.
    if (stored != null && !await _verifyPasswordAsync(currentPassword, stored)) {
      throw AuthException('Current password is incorrect.', statusCode: 401);
    }
    _db.updatePasswordHash(userId, await _hashPasswordAsync(newPassword));
  }

  void _validateNewPassword(String password) {
    if (password.length < minPasswordLength) {
      throw AuthException('Password must be at least $minPasswordLength characters long.');
    }
    if (password.length > 256) {
      throw AuthException('Password is too long.');
    }
  }

  // ---------------------------------------------------------------------------
  // Users
  // ---------------------------------------------------------------------------

  User? getUserById(String userId) => _db.getUserRecordById(userId)?.user;

  User? getUserByEmail(String email) => _db.getUserRecordByEmail(email)?.user;

  User updateUser(User updatedUser) {
    if (_db.getUserRecordById(updatedUser.id) == null) {
      throw AuthException('User not found.', statusCode: 404);
    }
    _db.upsertUser(updatedUser);
    return updatedUser;
  }

  /// Increments articles read count and maintains daily reading streak in SQLite.
  User? recordArticleRead(String userId) {
    final record = _db.getUserRecordById(userId);
    if (record == null) return null;
    final touched = _touchDailyStreak(record.user, record.lastActiveDate);
    final incremented = touched.copyWith(articlesReadCount: touched.articlesReadCount + 1);
    _db.upsertUser(incremented, lastActiveDate: _todayUtcString());
    return incremented;
  }

  User _touchDailyStreak(User user, String? lastActiveDate) {
    final today = _todayUtcString();
    if (lastActiveDate == today) return user;

    var nextStreak = user.readingStreakDays;
    if (lastActiveDate != null) {
      final prev = DateTime.tryParse(lastActiveDate);
      final cur = DateTime.tryParse(today);
      if (prev != null && cur != null) {
        final diffDays = cur.difference(prev).inDays;
        if (diffDays == 1) {
          nextStreak += 1;
        } else if (diffDays > 1) {
          nextStreak = 1;
        }
      }
    }
    final updated = user.copyWith(readingStreakDays: nextStreak);
    _db.upsertUser(updated, lastActiveDate: today);
    return updated;
  }

  String _todayUtcString() => DateTime.now().toUtc().toIso8601String().substring(0, 10);

  User _newUser({
    required String email,
    required String displayName,
    String? avatarUrl,
    String idPrefix = 'usr',
  }) {
    final rand = Random.secure();
    final suffix = List.generate(8, (_) => rand.nextInt(36).toRadixString(36)).join();
    return User(
      id: '${idPrefix}_${DateTime.now().millisecondsSinceEpoch}_$suffix',
      email: email,
      displayName: displayName,
      avatarUrl: avatarUrl,
      role: 'user',
      createdAt: DateTime.now(),
      preferences: const UserPreferences(),
      readingStreakDays: 1,
      articlesReadCount: 0,
    );
  }

  /// Grants Pro. Only call this after a payment provider has confirmed the
  /// charge (or in development).
  User upgradeSubscription(String userId, {String plan = 'annual', String paymentMethod = 'stripe'}) {
    final user = getUserById(userId);
    if (user == null) throw AuthException('User not found.', statusCode: 404);
    return updateUser(user.copyWith(subscriptionTier: 'pro', adFreeEnabled: true));
  }

  User cancelSubscription(String userId) {
    final user = getUserById(userId);
    if (user == null) throw AuthException('User not found.', statusCode: 404);
    return updateUser(user.copyWith(subscriptionTier: 'free', adFreeEnabled: false));
  }

  /// Toggles ad-free viewing. Only Pro subscribers can turn it on.
  User toggleAdFree(String userId) {
    final user = getUserById(userId);
    if (user == null) throw AuthException('User not found.', statusCode: 404);
    if (!user.adFreeEnabled && !user.isPro) {
      throw AuthException('Ad-free reading is part of ReadMore Pro.', statusCode: 403);
    }
    return updateUser(user.copyWith(adFreeEnabled: !user.adFreeEnabled));
  }

  // ---------------------------------------------------------------------------
  // JWT
  // ---------------------------------------------------------------------------

  /// Generates an HS256 JWT. `ver` ties the token to the user's current
  /// password so changing or resetting it signs out every other session.
  String generateToken(User user) {
    final now = DateTime.now().toUtc();
    final payload = {
      'sub': user.id,
      'email': user.email,
      'name': user.displayName,
      'role': user.role,
      'ver': _db.getUserRecordById(user.id)?.tokenVersion ?? 0,
      'iat': now.millisecondsSinceEpoch ~/ 1000,
      'exp': now.add(tokenDuration).millisecondsSinceEpoch ~/ 1000,
    };
    final headerB64 = _base64UrlEncode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'}));
    final payloadB64 = _base64UrlEncode(jsonEncode(payload));
    final unsignedToken = '$headerB64.$payloadB64';
    return '$unsignedToken.${_signHmac(unsignedToken, jwtSecret)}';
  }

  /// Verifies signature, algorithm and expiry, returning the claims or null.
  Map<String, dynamic>? verifyToken(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final unsignedToken = '${parts[0]}.${parts[1]}';
      if (!_constantTimeEquals(parts[2], _signHmac(unsignedToken, jwtSecret))) {
        return null;
      }
      final header = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[0]))))
          as Map<String, dynamic>;
      if (header['alg'] != 'HS256') return null;

      final claims = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))))
          as Map<String, dynamic>;
      final exp = claims['exp'];
      if (exp is! int) return null;
      if (DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000 >= exp) return null;
      return claims;
    } catch (_) {
      return null;
    }
  }

  /// Resolves the signed-in user for a bearer token, rejecting tokens issued
  /// before the user's last password change.
  User? authenticate(String token) {
    final claims = verifyToken(token);
    final sub = claims?['sub'];
    if (sub is! String) return null;
    final record = _db.getUserRecordById(sub);
    if (record == null) return null;
    final ver = claims!['ver'] is int ? claims['ver'] as int : 0;
    if (ver != record.tokenVersion) return null;
    return record.user;
  }

  String _signHmac(String data, String key) {
    final digest = Hmac(sha256, utf8.encode(key)).convert(utf8.encode(data));
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  String _base64UrlEncode(String input) => base64Url.encode(utf8.encode(input)).replaceAll('=', '');

  // ---------------------------------------------------------------------------
  // Password hashing (PBKDF2-HMAC-SHA256)
  // ---------------------------------------------------------------------------
  //
  // Stored as `pbkdf2_sha256$<iterations>$<salt>$<hash>`. Hashes from older
  // builds (`<sha256>$<salt>`) still verify and are upgraded on next login.

  /// Same work factor as a real hash, so a missing account costs as much
  /// time as a wrong password.
  String get _dummyHash => _encodeHash(passwordIterations, 'AAAAAAAAAAAAAAAAAAAAAA', 'invalid');

  Future<String> _hashPasswordAsync(String password) async {
    final salt = _generateRandomSalt();
    final iterations = passwordIterations;
    final hash = await Isolate.run(() => _pbkdf2(password, salt, iterations));
    return _encodeHash(iterations, salt, hash);
  }

  Future<bool> _verifyPasswordAsync(String password, String stored) async {
    final parts = stored.split('\$');
    if (parts.length == 4 && parts[0] == 'pbkdf2_sha256') {
      final iterations = int.tryParse(parts[1]);
      if (iterations == null || iterations < 1) return false;
      final salt = parts[2];
      final computed = await Isolate.run(() => _pbkdf2(password, salt, iterations));
      return _constantTimeEquals(computed, parts[3]);
    }
    if (parts.length == 2) {
      final legacy = sha256.convert(utf8.encode('${parts[1]}:$password:${parts[1]}')).toString();
      return _constantTimeEquals(legacy, parts[0]);
    }
    return false;
  }

  bool _needsRehash(String stored) {
    final parts = stored.split('\$');
    if (parts.length != 4 || parts[0] != 'pbkdf2_sha256') return true;
    return (int.tryParse(parts[1]) ?? 0) < passwordIterations;
  }

  static String _encodeHash(int iterations, String salt, String hash) =>
      'pbkdf2_sha256\$$iterations\$$salt\$$hash';

  static String _pbkdf2(String password, String salt, int iterations) {
    final hmac = Hmac(sha256, utf8.encode(password));
    final block = Uint8List.fromList([...utf8.encode(salt), 0, 0, 0, 1]);
    var u = hmac.convert(block).bytes;
    final out = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return base64Url.encode(out).replaceAll('=', '');
  }

  String _hashResetCode(String userId, String code) =>
      Hmac(sha256, utf8.encode(jwtSecret)).convert(utf8.encode('reset:$userId:$code')).toString();

  static bool _constantTimeEquals(String a, String b) {
    final ab = utf8.encode(a);
    final bb = utf8.encode(b);
    var diff = ab.length ^ bb.length;
    for (var i = 0; i < ab.length && i < bb.length; i++) {
      diff |= ab[i] ^ bb[i];
    }
    return diff == 0;
  }

  String _generateRandomSalt([int length = 16]) {
    final rand = Random.secure();
    return base64Url.encode(List<int>.generate(length, (_) => rand.nextInt(256))).replaceAll('=', '');
  }

  static String? _safeHttpsUrl(String? url) {
    if (url == null) return null;
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri.toString();
  }
}
