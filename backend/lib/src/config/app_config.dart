import 'dart:io';

/// Thrown at startup when the server is missing configuration it needs to run
/// safely (for example a JWT secret in production).
class ConfigurationException implements Exception {
  ConfigurationException(this.message);
  final String message;
  @override
  String toString() => 'ConfigurationException: $message';
}

/// Runtime configuration resolved from environment variables.
///
/// The server is **secure by default**: unless `READMORE_ENV=development` is
/// set explicitly, it runs with production behaviour. Demo conveniences (seed
/// stories, a demo account, reset codes echoed in responses, unpaid Pro
/// upgrades, Google sign-in without a verified token) only exist in
/// development mode.
class AppConfig {
  AppConfig({
    required this.isDevelopment,
    required this.jwtSecret,
    required this.publicBaseUrl,
    required this.webAppUrl,
    required this.allowedOrigins,
    this.googleClientId,
    this.adminToken,
    this.logoUrl,
    this.trustProxy = false,
    this.siteName = 'ReadMore News',
    int? passwordIterations,
    this.finnhubApiKey,
    this.commentBlocklist = const [],
  }) : passwordIterations = passwordIterations ?? (isDevelopment ? 10000 : 210000);

  /// Development defaults, used by tests and by `READMORE_ENV=development`.
  factory AppConfig.development({
    String publicBaseUrl = 'http://localhost:8085',
    String webAppUrl = 'http://localhost:8081',
  }) {
    return AppConfig(
      isDevelopment: true,
      jwtSecret: _devJwtSecret,
      publicBaseUrl: publicBaseUrl,
      webAppUrl: webAppUrl,
      allowedOrigins: const [],
    );
  }

  /// Resolves configuration from [env] (defaults to the process environment).
  ///
  /// Throws [ConfigurationException] when production mode is missing required
  /// values.
  factory AppConfig.fromEnvironment([Map<String, String>? env]) {
    final e = env ?? Platform.environment;
    String? read(String key) {
      final v = e[key]?.trim();
      return (v == null || v.isEmpty) ? null : v;
    }

    final mode = (read('READMORE_ENV') ?? 'production').toLowerCase();
    final isDev = mode == 'development' || mode == 'dev';

    final secret = read('READMORE_JWT_SECRET');
    if (!isDev && (secret == null || secret.length < 32)) {
      throw ConfigurationException(
        'READMORE_JWT_SECRET must be set to a random value of at least 32 characters. '
        'For local development set READMORE_ENV=development instead.',
      );
    }

    final publicUrl = read('READMORE_PUBLIC_URL');
    if (!isDev && publicUrl == null) {
      throw ConfigurationException(
        'READMORE_PUBLIC_URL must be set in production (e.g. https://readmore.news).',
      );
    }

    final origins = (read('READMORE_ALLOWED_ORIGINS') ?? '')
        .split(',')
        .map((o) => o.trim())
        .where((o) => o.isNotEmpty)
        .toList();

    return AppConfig(
      isDevelopment: isDev,
      jwtSecret: secret ?? _devJwtSecret,
      publicBaseUrl: _stripSlash(publicUrl ?? 'http://localhost:8085'),
      webAppUrl: _stripSlash(read('READMORE_WEB_URL') ?? publicUrl ?? 'http://localhost:8081'),
      allowedOrigins: origins,
      googleClientId: read('GOOGLE_CLIENT_ID'),
      adminToken: read('READMORE_ADMIN_TOKEN'),
      logoUrl: read('READMORE_LOGO_URL'),
      trustProxy: read('READMORE_TRUST_PROXY') == 'true',
      siteName: read('READMORE_SITE_NAME') ?? 'ReadMore News',
      passwordIterations: int.tryParse(read('READMORE_PASSWORD_ITERATIONS') ?? ''),
      finnhubApiKey: read('READMORE_FINNHUB_API_KEY'),
      commentBlocklist: (read('READMORE_COMMENT_BLOCKLIST') ?? '')
          .split(',')
          .map((w) => w.trim().toLowerCase())
          .where((w) => w.isNotEmpty)
          .toList(),
    );
  }

  static const _devJwtSecret = 'readmore-development-only-secret-do-not-use-in-production';

  static String _stripSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;

  final bool isDevelopment;
  bool get isProduction => !isDevelopment;

  final String jwtSecret;

  /// Public origin that serves crawlable pages, feeds and sitemaps.
  final String publicBaseUrl;

  /// Origin of the interactive web app that readers are sent to.
  final String webAppUrl;

  /// Browser origins allowed by CORS. Empty in development means any
  /// `localhost` / `127.0.0.1` origin.
  final List<String> allowedOrigins;

  /// OAuth web client ID. Google sign-in is disabled in production without it.
  final String? googleClientId;

  /// Shared secret for operational endpoints such as feed refresh.
  final String? adminToken;

  final String? logoUrl;

  /// Read the client IP from `X-Forwarded-For` (only behind a trusted proxy).
  final bool trustProxy;

  final String siteName;

  /// PBKDF2 work factor. Production defaults to 210,000 rounds (run the
  /// server AOT-compiled so a login stays well under a second); development
  /// uses 10,000 for speed. Existing hashes are upgraded on next login when
  /// this is raised.
  final int passwordIterations;

  /// Optional Finnhub key for stock and ETF quotes. Without it the markets
  /// widget shows crypto and currencies only.
  final String? finnhubApiKey;

  /// Extra words or phrases (comma-separated in `READMORE_COMMENT_BLOCKLIST`)
  /// that cause a comment to be rejected.
  final List<String> commentBlocklist;

  /// Demo stories, demo comments and the demo account.
  bool get seedDemoContent => isDevelopment;

  /// Reset codes are echoed in API responses so the flow can be tested
  /// without an email provider.
  bool get exposeResetCodes => isDevelopment;

  /// Pro upgrades without a payment provider.
  bool get allowUnpaidUpgrades => isDevelopment;
}
