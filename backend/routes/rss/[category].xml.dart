import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Response onRequest(RequestContext context, String category) {
  if (context.request.method != HttpMethod.get && context.request.method != HttpMethod.head) {
    return methodNotAllowed(['GET']);
  }
  final slug = category.endsWith('.xml') ? category.substring(0, category.length - 4) : category;
  final seo = context.read<AppContainer>().seoService;
  final xml = seo.generateRssFeed(category: slug);
  if (xml == null) {
    return Response(
      statusCode: 404,
      body: 'Unknown section "$slug".',
      headers: {'Content-Type': 'text/plain; charset=utf-8'},
    );
  }
  return cacheableResponse(
    context,
    body: xml,
    contentType: 'application/rss+xml; charset=utf-8',
    maxAgeSeconds: 600,
    lastModified: seo.latestPublishedAt(category: slug),
  );
}
