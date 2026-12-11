import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Short share link `/article/<id>` (used by the apps) → canonical story URL.
Response onRequest(RequestContext context, String id) {
  final container = context.read<AppContainer>();
  final article = container.newsRepository.getArticleById(id);
  if (article == null) {
    return Response(
      statusCode: 404,
      body: container.pageRenderer.renderNotFound(),
      headers: {'Content-Type': 'text/html; charset=utf-8'},
    );
  }
  return Response(statusCode: 301, headers: {'Location': container.seoService.articleUrl(article)});
}
