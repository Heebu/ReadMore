import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.get) return methodNotAllowed(['GET']);

  final container = context.read<AppContainer>();
  final repo = container.newsRepository;
  final article = await repo.getAndEnrichArticleById(id) ?? repo.getArticleByPermalink(id);
  if (article == null) throw ApiException(404, 'Article not found.');

  repo.incrementViews(article.id);
  final updatedArticle = repo.getArticleById(article.id) ?? article;
  final seo = container.seoService;

  return Response.json(
    body: {
      'article': updatedArticle.toJson(),
      'seo': {
        'canonicalUrl': seo.canonicalUrl(updatedArticle),
        'pageUrl': seo.articleUrl(updatedArticle),
        'schemaJsonLd': seo.generateJsonLd(updatedArticle),
        'metaTagsHtml': seo.generateMetaTags(updatedArticle),
      },
    },
    headers: {
      // API responses are not pages; crawlers should use /news/... instead.
      'X-Robots-Tag': 'noindex',
      'Cache-Control': 'private, max-age=60',
    },
  );
}
