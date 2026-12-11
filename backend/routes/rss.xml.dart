import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Response onRequest(RequestContext context) {
  if (context.request.method != HttpMethod.get && context.request.method != HttpMethod.head) {
    return methodNotAllowed(['GET']);
  }
  final seo = context.read<AppContainer>().seoService;
  return cacheableResponse(
    context,
    body: seo.generateRssFeed()!,
    contentType: 'application/rss+xml; charset=utf-8',
    maxAgeSeconds: 600,
    lastModified: seo.latestPublishedAt(),
  );
}
