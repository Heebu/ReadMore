import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

/// Semantic route kinds supported by ReadMore deep links (`readmore://` and `https://readmore.news`).
enum DeepLinkType {
  article,
  category,
  city,
  markets,
  search,
  resetPassword,
  archive,
  unknown,
}

/// Parsed deep-link destination carrying normalized target parameters.
class DeepLinkTarget {
  final DeepLinkType type;
  final String value;
  final Uri rawUri;

  const DeepLinkTarget({
    required this.type,
    required this.value,
    required this.rawUri,
  });

  /// Parses `readmore://` custom-scheme and `https://readmore.news/...` URIs.
  static DeepLinkTarget parse(Uri uri) {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();

    // Custom scheme puts the first segment into `host` (e.g. readmore://article/seed-top-1)
    if (uri.scheme == 'readmore') {
      final host = uri.host.toLowerCase();
      switch (host) {
        case 'article':
        case 'dispatch':
          final id = segments.isNotEmpty
              ? segments.first
              : (uri.queryParameters['id'] ?? '');
          if (id.isNotEmpty) {
            return DeepLinkTarget(
              type: DeepLinkType.article,
              value: id,
              rawUri: uri,
            );
          }
          break;
        case 'category':
          if (segments.isNotEmpty) {
            return DeepLinkTarget(
              type: DeepLinkType.category,
              value: segments.first,
              rawUri: uri,
            );
          }
          break;
        case 'city':
        case 'local':
          final city = segments.isNotEmpty
              ? Uri.decodeComponent(segments.first)
              : (uri.queryParameters['city'] ?? '');
          if (city.isNotEmpty) {
            return DeepLinkTarget(
              type: DeepLinkType.city,
              value: city,
              rawUri: uri,
            );
          }
          break;
        case 'markets':
          return DeepLinkTarget(
            type: DeepLinkType.markets,
            value: uri.queryParameters['sector'] ?? 'All',
            rawUri: uri,
          );
        case 'search':
          return DeepLinkTarget(
            type: DeepLinkType.search,
            value: uri.queryParameters['q'] ?? '',
            rawUri: uri,
          );
        case 'reset-password':
          return DeepLinkTarget(
            type: DeepLinkType.resetPassword,
            value: uri.queryParameters['code'] ??
                uri.queryParameters['token'] ??
                '',
            rawUri: uri,
          );
        case 'archive':
          return DeepLinkTarget(
            type: DeepLinkType.archive,
            value: '',
            rawUri: uri,
          );
      }
    }

    // Universal HTTPS link (https://readmore.news/...)
    if (segments.isNotEmpty) {
      final head = segments.first.toLowerCase();
      // Canonical story URLs are /news/<section>/<slug>-<id>; the backend
      // resolves the permalink segment.
      if (head == 'news' && segments.length >= 3) {
        return DeepLinkTarget(
          type: DeepLinkType.article,
          value: segments[2],
          rawUri: uri,
        );
      }
      if (head == 'section' && segments.length >= 2) {
        return DeepLinkTarget(
          type: DeepLinkType.category,
          value: segments[1],
          rawUri: uri,
        );
      }
      if ((head == 'article' || head == 'news' || head == 'dispatch') &&
          segments.length >= 2) {
        return DeepLinkTarget(
          type: DeepLinkType.article,
          value: segments[1],
          rawUri: uri,
        );
      }
      if (head == 'category' && segments.length >= 2) {
        return DeepLinkTarget(
          type: DeepLinkType.category,
          value: segments[1],
          rawUri: uri,
        );
      }
      if ((head == 'city' || head == 'local') && segments.length >= 2) {
        return DeepLinkTarget(
          type: DeepLinkType.city,
          value: Uri.decodeComponent(segments[1]),
          rawUri: uri,
        );
      }
      if (head == 'markets') {
        return DeepLinkTarget(
          type: DeepLinkType.markets,
          value: uri.queryParameters['sector'] ?? 'All',
          rawUri: uri,
        );
      }
      if (head == 'search') {
        return DeepLinkTarget(
          type: DeepLinkType.search,
          value: uri.queryParameters['q'] ?? '',
          rawUri: uri,
        );
      }
      if (head == 'reset-password') {
        return DeepLinkTarget(
          type: DeepLinkType.resetPassword,
          value: uri.queryParameters['token'] ??
              uri.queryParameters['code'] ??
              '',
          rawUri: uri,
        );
      }
    }

    return DeepLinkTarget(type: DeepLinkType.unknown, value: '', rawUri: uri);
  }

  @override
  String toString() => 'DeepLinkTarget(type: $type, value: $value)';
}

/// Manages incoming OS deep links (`app_links`) and generates shareable dispatch URIs.
class DeepLinkService {
  final AppLinks? _appLinks;
  StreamSubscription<Uri>? _subscription;
  void Function(DeepLinkTarget target)? _onTarget;

  DeepLinkService({this._appLinks});

  static String articleCustomUri(String articleId) =>
      'readmore://article/${Uri.encodeComponent(articleId)}';

  static String articleWebUri(String articleId) =>
      'https://readmore.news/article/${Uri.encodeComponent(articleId)}';

  Future<void> init(void Function(DeepLinkTarget target) onTarget) async {
    _onTarget = onTarget;
    if (kIsWeb) return;

    final links = _appLinks ?? AppLinks();
    try {
      final initialUri = await links.getInitialLink();
      if (initialUri != null) {
        dispatchUri(initialUri);
      }
    } catch (_) {}

    try {
      _subscription = links.uriLinkStream.listen(
        dispatchUri,
        onError: (_) {},
      );
    } catch (_) {}
  }

  /// Programmatically dispatches an incoming URI (used by notifications & tests).
  DeepLinkTarget dispatchUri(Uri uri) {
    final target = DeepLinkTarget.parse(uri);
    _onTarget?.call(target);
    return target;
  }

  DeepLinkTarget dispatchString(String uriString) =>
      dispatchUri(Uri.parse(uriString));

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
  }
}
