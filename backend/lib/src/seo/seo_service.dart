import 'dart:convert';
import 'dart:io';
import 'package:news_models/news_models.dart';
import '../news/feed_catalog.dart';
import '../news/news_repository.dart';

/// Search-engine and syndication output: robots.txt, sitemaps, RSS, meta
/// tags and Schema.org structured data.
///
/// ReadMore is an **aggregator**: nearly every story belongs to another
/// publisher. To follow Google's guidance on syndicated content:
/// * aggregated story pages declare the publisher's URL as canonical and are
///   `noindex, follow`, crediting the publisher as author and publisher;
/// * sitemaps list section pages and only content ReadMore itself published;
/// * the RSS feed links each item to the original story with a `<source>`;
/// * demo content never appears in any of these outputs.
class SeoService {
  SeoService({
    required NewsRepository newsRepo,
    this.baseUrl = 'https://readmore.news',
    this.siteName = 'ReadMore News',
    this.logoUrl,
  }) : _newsRepo = newsRepo;

  final NewsRepository _newsRepo;
  final String baseUrl;
  final String siteName;
  final String? logoUrl;

  static const _googleNewsMaxUrls = 1000;
  static const _googleNewsWindow = Duration(hours: 48);

  // ---------------------------------------------------------------------------
  // URLs & classification
  // ---------------------------------------------------------------------------

  String articleUrl(Article a) => '$baseUrl/news/${Uri.encodeComponent(a.category)}/${a.slug}-${a.id}';

  String sectionUrl(String slug) => '$baseUrl/section/${Uri.encodeComponent(slug)}';

  /// Stories ReadMore published itself (hosted on our own domain).
  bool isOriginal(Article a) {
    final host = Uri.tryParse(baseUrl)?.host;
    if (host == null || host.isEmpty) return false;
    final d = a.source.domain.toLowerCase();
    return d == host || d == 'www.$host' || host == 'www.$d';
  }

  /// Canonical URL: our page for original reporting, the publisher's URL for
  /// aggregated stories.
  String canonicalUrl(Article a) =>
      isOriginal(a) || !a.originalUrl.startsWith('http') ? articleUrl(a) : a.originalUrl;

  List<Article> _public({String? category, int limit = 50}) => _newsRepo
      .getArticles(category: category, limit: limit * 2)
      .where((a) => !_newsRepo.isDemoArticle(a))
      .take(limit)
      .toList();

  /// Newest publication time among public stories (for Last-Modified).
  DateTime? latestPublishedAt({String? category}) {
    final list = _public(category: category, limit: 1);
    return list.isEmpty ? null : list.first.publishedAt;
  }

  // ---------------------------------------------------------------------------
  // robots.txt
  // ---------------------------------------------------------------------------

  String generateRobotsTxt() {
    return '''
# $siteName
User-agent: *
Allow: /
Disallow: /api/
Disallow: /admin/

Sitemap: $baseUrl/sitemap.xml
Sitemap: $baseUrl/sitemap_news.xml
'''
        .trim();
  }

  // ---------------------------------------------------------------------------
  // Sitemaps
  // ---------------------------------------------------------------------------

  /// Google News sitemap: original stories from the last 48 hours, at most
  /// 1,000 URLs, under ReadMore's publication name.
  String generateGoogleNewsSitemap() {
    final now = DateTime.now();
    final recent = _newsRepo
        .getArticles(limit: 5000)
        .where((a) => !_newsRepo.isDemoArticle(a) && isOriginal(a))
        .where((a) => now.difference(a.publishedAt) <= _googleNewsWindow)
        .take(_googleNewsMaxUrls);

    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"')
      ..writeln('        xmlns:news="http://www.google.com/schemas/sitemap-news/0.9">');

    for (final article in recent) {
      buffer
        ..writeln('  <url>')
        ..writeln('    <loc>${escapeXml(articleUrl(article))}</loc>')
        ..writeln('    <news:news>')
        ..writeln('      <news:publication>')
        ..writeln('        <news:name>${escapeXml(siteName)}</news:name>')
        ..writeln('        <news:language>${escapeXml(_languageCode(article.source.language))}</news:language>')
        ..writeln('      </news:publication>')
        ..writeln('      <news:publication_date>${_w3cDate(article.publishedAt)}</news:publication_date>')
        ..writeln('      <news:title>${escapeXml(article.title)}</news:title>')
        ..writeln('    </news:news>')
        ..writeln('  </url>');
    }

    buffer.writeln('</urlset>');
    return buffer.toString();
  }

  /// Standard sitemap: home, section pages and original stories. Aggregated
  /// stories are left out because their canonical URL is the publisher's.
  String generateStandardSitemap() {
    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">');

    final latest = latestPublishedAt();
    buffer
      ..writeln('  <url>')
      ..writeln('    <loc>${escapeXml('$baseUrl/')}</loc>')
      ..writeln(latest != null ? '    <lastmod>${_w3cDate(latest)}</lastmod>' : '')
      ..writeln('  </url>');

    for (final cat in NewsCategory.allCategories) {
      final last = latestPublishedAt(category: cat.slug);
      buffer
        ..writeln('  <url>')
        ..writeln('    <loc>${escapeXml(sectionUrl(cat.slug))}</loc>')
        ..writeln(last != null ? '    <lastmod>${_w3cDate(last)}</lastmod>' : '')
        ..writeln('  </url>');
    }

    for (final article in _newsRepo.getArticles(limit: 5000)) {
      if (_newsRepo.isDemoArticle(article) || !isOriginal(article)) continue;
      buffer
        ..writeln('  <url>')
        ..writeln('    <loc>${escapeXml(articleUrl(article))}</loc>')
        ..writeln('    <lastmod>${_w3cDate(article.publishedAt)}</lastmod>')
        ..writeln('  </url>');
    }

    buffer.writeln('</urlset>');
    // Drop blank lines left by sections without a lastmod.
    return buffer.toString().split('\n').where((l) => l.trim().isNotEmpty).join('\n');
  }

  // ---------------------------------------------------------------------------
  // RSS 2.0
  // ---------------------------------------------------------------------------

  /// RSS 2.0 feed, optionally for one section. Returns null for an unknown
  /// section so the route can answer 404.
  String? generateRssFeed({String? category}) {
    final categoryObj = category != null ? NewsCategory.findBySlug(category) : null;
    if (category != null && categoryObj == null) return null;

    final articles = _public(category: category, limit: 50);
    final feedTitle = categoryObj != null ? '$siteName — ${categoryObj.name}' : siteName;
    final feedUrl = category != null ? '$baseUrl/rss/$category.xml' : '$baseUrl/rss.xml';
    final channelLink = category != null ? sectionUrl(category) : '$baseUrl/';
    final lastBuild = articles.isEmpty ? DateTime.now() : articles.first.publishedAt;

    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<rss version="2.0" xmlns:atom="http://www.w3.org/2005/Atom" xmlns:media="http://search.yahoo.com/mrss/">')
      ..writeln('  <channel>')
      ..writeln('    <title>${escapeXml(feedTitle)}</title>')
      ..writeln('    <link>${escapeXml(channelLink)}</link>')
      ..writeln('    <description>${escapeXml('Headlines from trusted publishers, collected by $siteName. Each item links to the original story.')}</description>')
      ..writeln('    <language>en</language>')
      ..writeln('    <lastBuildDate>${HttpDate.format(lastBuild.toUtc())}</lastBuildDate>')
      ..writeln('    <ttl>15</ttl>')
      ..writeln('    <atom:link href="${escapeXml(feedUrl)}" rel="self" type="application/rss+xml" />');

    for (final article in articles) {
      final link = article.originalUrl.startsWith('http') ? article.originalUrl : articleUrl(article);
      buffer
        ..writeln('    <item>')
        ..writeln('      <title>${escapeXml(article.title)}</title>')
        ..writeln('      <link>${escapeXml(link)}</link>')
        ..writeln('      <guid isPermaLink="false">${escapeXml('readmore:${article.id}')}</guid>')
        ..writeln('      <pubDate>${HttpDate.format(article.publishedAt.toUtc())}</pubDate>')
        ..writeln('      <description>${escapeXml(article.summary)}</description>')
        ..writeln('      <source url="${escapeXml(_sourceFeedUrl(article))}">${escapeXml(article.source.name)}</source>')
        ..writeln('      <category>${escapeXml(article.category)}</category>');
      if (article.imageUrl != null) {
        buffer.writeln('      <media:content url="${escapeXml(article.imageUrl!)}" medium="image" />');
      }
      buffer.writeln('    </item>');
    }

    buffer
      ..writeln('  </channel>')
      ..writeln('</rss>');
    return buffer.toString();
  }

  String _sourceFeedUrl(Article a) {
    for (final f in FeedCatalog.feeds) {
      if (f.id == a.source.id) return f.url;
    }
    return 'https://${a.source.domain}';
  }

  // ---------------------------------------------------------------------------
  // Structured data & meta tags
  // ---------------------------------------------------------------------------

  /// Schema.org JSON-LD. Aggregated stories credit the original publisher as
  /// author and publisher and point to its URL.
  Map<String, dynamic> generateJsonLd(Article article) {
    final pageUrl = articleUrl(article);
    final original = isOriginal(article);
    final categoryName = NewsCategory.findBySlug(article.category)?.name ?? article.category;
    final publisherOrg = original
        ? {
            '@type': 'NewsMediaOrganization',
            '@id': '$baseUrl/#organization',
            'name': siteName,
            'url': baseUrl,
            if (logoUrl != null) 'logo': {'@type': 'ImageObject', 'url': logoUrl},
          }
        : {
            '@type': 'NewsMediaOrganization',
            'name': article.source.name,
            'url': 'https://${article.source.domain}',
          };

    return {
      '@context': 'https://schema.org',
      '@graph': [
        {
          '@type': 'NewsArticle',
          '@id': '$pageUrl#article',
          'headline': article.title.length > 110 ? '${article.title.substring(0, 107)}...' : article.title,
          'description': article.summary,
          'inLanguage': _languageCode(article.source.language),
          'url': canonicalUrl(article),
          'mainEntityOfPage': canonicalUrl(article),
          if (!original) 'isBasedOn': article.originalUrl,
          if (article.imageUrl != null) 'image': [article.imageUrl],
          'datePublished': _w3cDate(article.publishedAt),
          'author': [publisherOrg],
          'publisher': publisherOrg,
          'articleSection': categoryName,
          if (article.tags.isNotEmpty) 'keywords': article.tags,
          if (original)
            'speakable': {
              '@type': 'SpeakableSpecification',
              'cssSelector': ['.article-headline', '.article-summary'],
            },
        },
        {
          '@type': 'BreadcrumbList',
          '@id': '$pageUrl#breadcrumb',
          'itemListElement': [
            {'@type': 'ListItem', 'position': 1, 'name': 'Home', 'item': '$baseUrl/'},
            {'@type': 'ListItem', 'position': 2, 'name': categoryName, 'item': sectionUrl(article.category)},
            {'@type': 'ListItem', 'position': 3, 'name': article.title, 'item': pageUrl},
          ],
        },
      ],
    };
  }

  /// `<head>` tags for a story page.
  String generateMetaTags(Article article) {
    final pageUrl = articleUrl(article);
    final original = isOriginal(article);
    final image = article.imageUrl ?? logoUrl;
    final e = escapeXml;
    final robots = original
        ? 'index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1'
        : 'noindex, follow';

    return '''
<title>${e(article.title)} | ${e(siteName)}</title>
<meta name="description" content="${e(article.summary)}" />
<link rel="canonical" href="${e(canonicalUrl(article))}" />
<meta name="robots" content="$robots" />
<link rel="alternate" type="application/rss+xml" title="${e(siteName)}" href="${e('$baseUrl/rss.xml')}" />
<link rel="alternate" type="application/rss+xml" title="${e('$siteName — ${article.category}')}" href="${e('$baseUrl/rss/${article.category}.xml')}" />
<meta property="og:site_name" content="${e(siteName)}" />
<meta property="og:type" content="article" />
<meta property="og:url" content="${e(pageUrl)}" />
<meta property="og:title" content="${e(article.title)}" />
<meta property="og:description" content="${e(article.summary)}" />
${image != null ? '<meta property="og:image" content="${e(image)}" />' : ''}
<meta property="article:published_time" content="${_w3cDate(article.publishedAt)}" />
<meta property="article:section" content="${e(article.category)}" />
<meta name="twitter:card" content="${image != null ? 'summary_large_image' : 'summary'}" />
<meta name="twitter:title" content="${e(article.title)}" />
<meta name="twitter:description" content="${e(article.summary)}" />
${image != null ? '<meta name="twitter:image" content="${e(image)}" />' : ''}
<script type="application/ld+json">${jsonForScript(generateJsonLd(article))}</script>
'''
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .join('\n');
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// JSON safe to embed in a `<script>` element.
  static String jsonForScript(Object value) => jsonEncode(value)
      .replaceAll('<', r'\u003c')
      .replaceAll('>', r'\u003e')
      .replaceAll('&', r'\u0026');

  static String _w3cDate(DateTime d) {
    final u = d.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year.toString().padLeft(4, '0')}-${two(u.month)}-${two(u.day)}'
        'T${two(u.hour)}:${two(u.minute)}:${two(u.second)}Z';
  }

  static String _languageCode(String? lang) {
    final l = (lang ?? 'en').trim().toLowerCase();
    return l.isEmpty ? 'en' : l.split(RegExp('[-_]')).first;
  }

  static String escapeXml(String text) => text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}
