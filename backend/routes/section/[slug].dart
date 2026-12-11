import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:news_models/news_models.dart';

/// Public section page: `/section/<slug>`.
Response onRequest(RequestContext context, String slug) {
  if (context.request.method != HttpMethod.get && context.request.method != HttpMethod.head) {
    return methodNotAllowed(['GET']);
  }
  final container = context.read<AppContainer>();
  if (NewsCategory.findBySlug(slug) == null) {
    return Response(
      statusCode: 404,
      body: container.pageRenderer.renderNotFound(),
      headers: {'Content-Type': 'text/html; charset=utf-8'},
    );
  }
  return cacheableResponse(
    context,
    body: container.pageRenderer.renderSection(slug),
    contentType: 'text/html; charset=utf-8',
    maxAgeSeconds: 300,
    lastModified: container.seoService.latestPublishedAt(category: slug),
  );
}
