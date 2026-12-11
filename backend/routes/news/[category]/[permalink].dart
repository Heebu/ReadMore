import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Public story page: `/news/<section>/<slug>-<id>`.
Response onRequest(RequestContext context, String category, String permalink) {
  if (context.request.method != HttpMethod.get && context.request.method != HttpMethod.head) {
    return methodNotAllowed(['GET']);
  }
  final container = context.read<AppContainer>();
  final repo = container.newsRepository;
  final article = repo.getArticleByPermalink(permalink);

  if (article == null || repo.isDemoArticle(article) && container.config.isProduction) {
    return Response(
      statusCode: 404,
      body: container.pageRenderer.renderNotFound(),
      headers: {'Content-Type': 'text/html; charset=utf-8'},
    );
  }

  // Old or mistyped URLs redirect permanently to the canonical path.
  final canonicalPath = Uri.parse(container.seoService.articleUrl(article)).path;
  if (context.request.uri.path != canonicalPath) {
    return Response(statusCode: 301, headers: {'Location': container.seoService.articleUrl(article)});
  }

  return cacheableResponse(
    context,
    body: container.pageRenderer.renderArticle(article),
    contentType: 'text/html; charset=utf-8',
    maxAgeSeconds: 300,
    lastModified: article.publishedAt,
  );
}
