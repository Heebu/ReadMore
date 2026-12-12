import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:news_models/news_models.dart';
import '../auth/auth_service.dart';
import '../config/app_config.dart';
import '../container.dart';

/// An error with an HTTP status that the error middleware turns into a JSON
/// response `{ "error": message }`.
class ApiException implements Exception {
  ApiException(this.statusCode, this.message);
  final int statusCode;
  final String message;
  @override
  String toString() => message;
}

/// Reads the request body as a JSON object. Empty bodies yield `{}`; anything
/// that is not a JSON object is a 400.
Future<Map<String, dynamic>> readJsonBody(RequestContext context, {int maxBytes = 64 * 1024}) async {
  final body = await context.request.body();
  if (body.length > maxBytes) {
    throw ApiException(HttpStatus.requestEntityTooLarge, 'Request body is too large.');
  }
  if (body.trim().isEmpty) return <String, dynamic>{};
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    throw ApiException(HttpStatus.badRequest, 'Request body must be valid JSON.');
  }
  if (decoded is! Map<String, dynamic>) {
    throw ApiException(HttpStatus.badRequest, 'Request body must be a JSON object.');
  }
  return decoded;
}

/// Reads an optional string field, rejecting other JSON types.
String? optString(Map<String, dynamic> json, String key) {
  final v = json[key];
  if (v == null) return null;
  if (v is! String) throw ApiException(HttpStatus.badRequest, '"$key" must be a string.');
  return v;
}

/// The signed-in user, or a 401.
User requireUser(RequestContext context) {
  final user = context.read<User?>();
  if (user == null) {
    throw ApiException(HttpStatus.unauthorized, 'Authentication required.');
  }
  return user;
}

/// Allows admins (role `admin`) or callers presenting `X-Admin-Token`.
void requireAdmin(RequestContext context) {
  final user = context.read<User?>();
  if (user?.role == 'admin') return;
  final expected = context.read<AppContainer>().config.adminToken;
  final given = context.request.headers['x-admin-token'];
  if (expected != null && given != null && _constantTimeEquals(given, expected)) return;
  throw ApiException(HttpStatus.forbidden, 'This operation requires administrator access.');
}

/// Parses `limit` / `offset` query parameters with bounds.
({int limit, int offset}) parsePaging(
  Map<String, String> params, {
  int defaultLimit = 20,
  int maxLimit = 100,
}) {
  final limit = (int.tryParse(params['limit'] ?? '') ?? defaultLimit).clamp(1, maxLimit);
  final offset = (int.tryParse(params['offset'] ?? '') ?? 0).clamp(0, 100000);
  return (limit: limit, offset: offset);
}

String methodNotAllowedMessage(List<String> allowed) => 'Method not allowed. Use ${allowed.join(' or ')}.';

Response methodNotAllowed(List<String> allowed) => Response.json(
      statusCode: HttpStatus.methodNotAllowed,
      body: {'error': methodNotAllowedMessage(allowed)},
      headers: {'Allow': allowed.join(', ')},
    );

/// Builds a cacheable text response with a strong ETag and answers
/// `If-None-Match` with 304.
Response cacheableResponse(
  RequestContext context, {
  required String body,
  required String contentType,
  required int maxAgeSeconds,
  DateTime? lastModified,
  int statusCode = HttpStatus.ok,
}) {
  final etag = '"${sha1.convert(utf8.encode(body))}"';
  final headers = <String, String>{
    'Content-Type': contentType,
    'Cache-Control': 'public, max-age=$maxAgeSeconds, stale-while-revalidate=${maxAgeSeconds * 2}',
    'ETag': etag,
    if (lastModified != null) 'Last-Modified': HttpDate.format(lastModified.toUtc()),
  };
  final ifNoneMatch = context.request.headers['if-none-match'];
  if (statusCode == HttpStatus.ok && ifNoneMatch != null &&
      ifNoneMatch.split(',').map((e) => e.trim()).contains(etag)) {
    return Response(statusCode: HttpStatus.notModified, headers: headers);
  }
  return Response(statusCode: statusCode, body: body, headers: headers);
}

/// Client IP, honouring `X-Forwarded-For` only behind a trusted proxy.
String clientIp(RequestContext context, AppConfig config) {
  if (config.trustProxy) {
    final fwd = context.request.headers['x-forwarded-for'];
    if (fwd != null && fwd.trim().isNotEmpty) return fwd.split(',').first.trim();
  }
  try {
    return context.request.connectionInfo.remoteAddress.address;
  } catch (_) {
    return 'unknown';
  }
}

bool _constantTimeEquals(String a, String b) {
  final ab = utf8.encode(a);
  final bb = utf8.encode(b);
  var diff = ab.length ^ bb.length;
  for (var i = 0; i < ab.length && i < bb.length; i++) {
    diff |= ab[i] ^ bb[i];
  }
  return diff == 0;
}

// -----------------------------------------------------------------------------
// Middleware
// -----------------------------------------------------------------------------

/// Turns exceptions into JSON errors and hides internal details from clients.
Middleware errorHandlingMiddleware() {
  return (handler) {
    return (context) async {
      try {
        return await handler(context);
      } on ApiException catch (e) {
        return Response.json(statusCode: e.statusCode, body: {'error': e.message});
      } on AuthException catch (e) {
        return Response.json(statusCode: e.statusCode, body: {'error': e.message});
      } on FormatException catch (e) {
        return Response.json(statusCode: HttpStatus.badRequest, body: {'error': 'Invalid request: ${e.message}'});
      } on TypeError {
        return Response.json(statusCode: HttpStatus.badRequest, body: {'error': 'Invalid request payload.'});
      } on ArgumentError catch (e) {
        return Response.json(statusCode: HttpStatus.badRequest, body: {'error': 'Invalid request: ${e.message}'});
      } catch (e, st) {
        stderr.writeln('[error] ${context.request.method.value} ${context.request.uri.path}: $e\n$st');
        return Response.json(statusCode: HttpStatus.internalServerError, body: {'error': 'Internal server error.'});
      }
    };
  };
}

/// CORS with an origin allowlist. In development any localhost origin is
/// accepted when no list is configured.
Middleware corsMiddleware() {
  const allowMethods = 'GET, POST, PUT, DELETE, OPTIONS';
  const allowHeaders = 'Origin, Content-Type, Authorization, Accept, If-None-Match';

  return (handler) {
    return (context) async {
      final config = context.read<AppContainer>().config;
      final origin = context.request.headers['origin'];
      final allowed = origin != null && _isOriginAllowed(origin, config);

      final corsHeaders = <String, String>{
        'Vary': 'Origin',
        if (allowed) 'Access-Control-Allow-Origin': origin,
        if (allowed) 'Access-Control-Allow-Methods': allowMethods,
        if (allowed) 'Access-Control-Allow-Headers': allowHeaders,
        if (allowed) 'Access-Control-Max-Age': '600',
      };

      if (context.request.method == HttpMethod.options) {
        return Response(statusCode: allowed ? HttpStatus.noContent : HttpStatus.forbidden, headers: corsHeaders);
      }
      final response = await handler(context);
      return response.copyWith(headers: {...response.headers, ...corsHeaders});
    };
  };
}

bool _isOriginAllowed(String origin, AppConfig config) {
  if (config.allowedOrigins.contains('*')) return true;
  if (config.allowedOrigins.contains(origin)) return true;
  if (config.allowedOrigins.isEmpty && config.isDevelopment) {
    final uri = Uri.tryParse(origin);
    return uri != null && (uri.host == 'localhost' || uri.host == '127.0.0.1');
  }
  return false;
}

/// Baseline response hardening headers.
Middleware securityHeadersMiddleware() {
  return (handler) {
    return (context) async {
      final response = await handler(context);
      return response.copyWith(
        headers: {
          'X-Content-Type-Options': 'nosniff',
          'Referrer-Policy': 'strict-origin-when-cross-origin',
          'X-Frame-Options': 'SAMEORIGIN',
          ...response.headers,
        },
      );
    };
  };
}

// -----------------------------------------------------------------------------
// Rate limiting
// -----------------------------------------------------------------------------

class _Rule {
  const _Rule(this.name, this.limit, this.window);
  final String name;
  final int limit;
  final Duration window;
}

/// Fixed-window, in-memory rate limiter keyed by client IP and rule. Suitable
/// for a single instance; use a shared store when running several.
class RateLimiter {
  final Map<String, ({DateTime windowStart, int count})> _buckets = {};
  DateTime _lastSweep = DateTime.now();

  /// Returns seconds to wait, or null when the request is allowed.
  int? hit(String key, int limit, Duration window) {
    final now = DateTime.now();
    if (now.difference(_lastSweep) > const Duration(minutes: 5)) {
      _buckets.removeWhere((_, b) => now.difference(b.windowStart) > const Duration(hours: 1));
      _lastSweep = now;
    }
    final b = _buckets[key];
    if (b == null || now.difference(b.windowStart) >= window) {
      _buckets[key] = (windowStart: now, count: 1);
      return null;
    }
    if (b.count >= limit) {
      return (window - now.difference(b.windowStart)).inSeconds.clamp(1, window.inSeconds);
    }
    _buckets[key] = (windowStart: b.windowStart, count: b.count + 1);
    return null;
  }

  void reset() => _buckets.clear();
}

final RateLimiter globalRateLimiter = RateLimiter();

_Rule _ruleFor(HttpMethod method, String path) {
  if (method == HttpMethod.post) {
    switch (path) {
      case '/api/auth/login':
      case '/api/auth/register':
      case '/api/auth/google':
      case '/api/auth/change_password':
        return const _Rule('auth', 10, Duration(minutes: 5));
      case '/api/auth/forgot_password':
        return const _Rule('forgot', 5, Duration(minutes: 15));
      case '/api/auth/reset_password':
        return const _Rule('reset', 10, Duration(minutes: 15));
      case '/api/ads':
        return const _Rule('ads-create', 5, Duration(hours: 1));
      case '/api/news/refresh':
        return const _Rule('refresh', 2, Duration(minutes: 5));
      case '/api/ads/click':
        return const _Rule('ad-click', 30, Duration(minutes: 1));
      case '/api/comments/report':
        return const _Rule('comment-report', 20, Duration(hours: 1));
    }
    if (path.endsWith('/comments')) return const _Rule('comment', 5, Duration(minutes: 1));
  }
  if (method == HttpMethod.get || method == HttpMethod.head || method == HttpMethod.options) {
    return const _Rule('read', 300, Duration(minutes: 1));
  }
  return const _Rule('write', 60, Duration(minutes: 1));
}

Middleware rateLimitMiddleware({RateLimiter? limiter}) {
  final rl = limiter ?? globalRateLimiter;
  return (handler) {
    return (context) async {
      final config = context.read<AppContainer>().config;
      final rule = _ruleFor(context.request.method, context.request.uri.path);
      final ip = clientIp(context, config);
      final retryAfter = rl.hit('${rule.name}|$ip', rule.limit, rule.window);
      if (retryAfter != null) {
        return Response.json(
          statusCode: HttpStatus.tooManyRequests,
          body: {'error': 'Too many requests. Please try again in $retryAfter seconds.'},
          headers: {'Retry-After': '$retryAfter'},
        );
      }
      return handler(context);
    };
  };
}


/// One JSON line per request on stdout (method, path without query string,
/// status, duration). Query strings are left out so tokens and search terms
/// are not logged.
Middleware requestLoggingMiddleware({void Function(String line)? sink}) {
  final write = sink ?? stdout.writeln;
  return (handler) {
    return (context) async {
      final watch = Stopwatch()..start();
      final req = context.request;
      var status = 500;
      try {
        final res = await handler(context);
        status = res.statusCode;
        return res;
      } finally {
        if (req.uri.path != '/healthz') {
          write(jsonEncode({
            'ts': DateTime.now().toUtc().toIso8601String(),
            'method': req.method.value,
            'path': req.uri.path,
            'status': status,
            'ms': watch.elapsedMilliseconds,
          }));
        }
      }
    };
  };
}
