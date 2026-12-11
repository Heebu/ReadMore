import 'package:news_models/news_models.dart';
import '../config/app_config.dart';
import '../news/news_repository.dart';
import 'seo_service.dart';

/// Server-rendered HTML for the public URLs that feeds, sitemaps and social
/// shares point to (`/news/<section>/<slug>-<id>` and `/section/<slug>`).
///
/// The interactive reader is the client-side web app; these pages exist so
/// crawlers and link previews get real HTML with meta tags and structured
/// data, and so every shared link resolves. Story pages show the headline, a
/// short excerpt and a prominent link to the original publisher.
class PageRenderer {
  PageRenderer({
    required SeoService seo,
    required NewsRepository newsRepo,
    required AppConfig config,
  })  : _seo = seo,
        _repo = newsRepo,
        _config = config;

  final SeoService _seo;
  final NewsRepository _repo;
  final AppConfig _config;

  static String _e(String s) => SeoService.escapeXml(s);

  String renderArticle(Article a) {
    final categoryName = NewsCategory.findBySlug(a.category)?.name ?? a.category;
    final original = _seo.isOriginal(a);
    final published = a.publishedAt.toUtc();
    final body = StringBuffer()
      ..writeln('<nav class="crumbs"><a href="${_e('${_seo.baseUrl}/')}">Home</a> › '
          '<a href="${_e(_seo.sectionUrl(a.category))}">${_e(categoryName)}</a></nav>')
      ..writeln('<article>')
      ..writeln('<h1 class="article-headline">${_e(a.title)}</h1>')
      ..writeln('<p class="byline">${original ? 'By ${_e(_config.siteName)}' : 'From <strong>${_e(a.source.name)}</strong>'}'
          ' · <time datetime="${published.toIso8601String()}">${_e(_humanDate(published))}</time></p>');
    if (a.imageUrl != null) {
      body.writeln('<img src="${_e(a.imageUrl!)}" alt="" loading="lazy" referrerpolicy="no-referrer">');
    }
    body.writeln('<p class="article-summary">${_e(a.summary)}</p>');
    if (original) {
      for (final para in (a.content ?? '').split(RegExp(r'\n\s*\n'))) {
        if (para.trim().isNotEmpty) body.writeln('<p>${_e(para.trim())}</p>');
      }
    } else if (a.originalUrl.startsWith('http')) {
      body.writeln('<p class="read-original"><a href="${_e(a.originalUrl)}" rel="noopener">'
          'Read the full story at ${_e(a.source.name)} →</a></p>');
    }
    body
      ..writeln('</article>')
      ..writeln('<p class="app-link"><a href="${_e(_config.webAppUrl)}">Open ${_e(_config.siteName)}</a></p>');

    return _page(head: _seo.generateMetaTags(a), body: body.toString());
  }

  String renderSection(String slug) {
    final category = NewsCategory.findBySlug(slug);
    final name = category?.name ?? slug;
    final url = _seo.sectionUrl(slug);
    final articles = _repo
        .getArticles(category: slug, limit: 60)
        .where((a) => !_repo.isDemoArticle(a))
        .take(30)
        .toList();
    final description = '$name headlines from trusted publishers, collected by ${_config.siteName}.';

    final head = '''
<title>${_e(name)} | ${_e(_config.siteName)}</title>
<meta name="description" content="${_e(description)}" />
<link rel="canonical" href="${_e(url)}" />
<meta name="robots" content="index, follow, max-image-preview:large" />
<link rel="alternate" type="application/rss+xml" title="${_e('${_config.siteName} — $name')}" href="${_e('${_seo.baseUrl}/rss/$slug.xml')}" />
<meta property="og:site_name" content="${_e(_config.siteName)}" />
<meta property="og:type" content="website" />
<meta property="og:url" content="${_e(url)}" />
<meta property="og:title" content="${_e(name)}" />
<meta property="og:description" content="${_e(description)}" />
<script type="application/ld+json">${SeoService.jsonForScript({
      '@context': 'https://schema.org',
      '@type': 'CollectionPage',
      'name': name,
      'url': url,
      'isPartOf': {'@type': 'WebSite', 'name': _config.siteName, 'url': '${_seo.baseUrl}/'},
    })}</script>''';

    final body = StringBuffer()
      ..writeln('<nav class="crumbs"><a href="${_e('${_seo.baseUrl}/')}">Home</a></nav>')
      ..writeln('<h1>${_e(name)}</h1>');
    if (articles.isEmpty) {
      body.writeln('<p>No stories yet. Check back soon.</p>');
    } else {
      body.writeln('<ol class="stories">');
      for (final a in articles) {
        body.writeln('<li><a href="${_e(_seo.articleUrl(a))}">${_e(a.title)}</a> '
            '<span class="meta">${_e(a.source.name)} · <time datetime="${a.publishedAt.toUtc().toIso8601String()}">'
            '${_e(_humanDate(a.publishedAt.toUtc()))}</time></span></li>');
      }
      body.writeln('</ol>');
    }
    return _page(head: head, body: body.toString());
  }

  String renderNotFound() => _page(
        head: '<title>Not found | ${_e(_config.siteName)}</title>\n<meta name="robots" content="noindex" />',
        body: '<h1>Story not found</h1><p>It may have expired from our index. '
            '<a href="${_e('${_seo.baseUrl}/')}">Go to the front page</a>.</p>',
      );

  String _page({required String head, required String body}) => '''
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
$head
<style>
body{max-width:720px;margin:2rem auto;padding:0 1rem;font:18px/1.6 Georgia,'Times New Roman',serif;color:#111;background:#fff}
a{color:#111}h1{font-size:2rem;line-height:1.2;margin:.5rem 0}
.crumbs,.byline,.meta,.app-link{font:14px/1.4 system-ui,sans-serif;color:#555}
img{max-width:100%;height:auto}.read-original a{font-weight:bold}
ol.stories{padding-left:1.2rem}ol.stories li{margin:.6rem 0}
@media (prefers-color-scheme:dark){body{background:#111;color:#eee}a{color:#eee}.crumbs,.byline,.meta,.app-link{color:#aaa}}
</style>
</head>
<body>
<header><a href="${_e('${_seo.baseUrl}/')}"><strong>${_e(_config.siteName)}</strong></a></header>
<main>
$body
</main>
</body>
</html>
''';

  static String _humanDate(DateTime utc) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = utc.hour.toString().padLeft(2, '0');
    final mm = utc.minute.toString().padLeft(2, '0');
    return '${months[utc.month - 1]} ${utc.day}, ${utc.year}, $hh:$mm UTC';
  }
}
