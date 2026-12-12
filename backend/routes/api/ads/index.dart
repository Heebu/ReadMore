import 'dart:math';
import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:news_models/news_models.dart';

Future<Response> onRequest(RequestContext context) async {
  final container = context.read<AppContainer>();

  switch (context.request.method) {
    // GET: active ads with filters.
    case HttpMethod.get:
      final params = context.request.uri.queryParameters;
      final placement = AdPlacement.values.where((p) => p.name == params['placement']).firstOrNull;
      final format = AdFormat.values.where((f) => f.name == params['format']).firstOrNull;
      final ads = container.newsRepository.getSponsoredAds(
        placement: placement,
        category: params['category'],
        format: format,
      );
      return Response.json(body: {'count': ads.length, 'ads': ads.map((a) => a.toJson()).toList()});

    // POST: submit a campaign. Signed-in advertisers only; in production new
    // campaigns wait for review before they are shown.
    case HttpMethod.post:
      final user = requireUser(context);
      final json = await readJsonBody(context);
      final SponsoredAd submitted;
      try {
        submitted = SponsoredAd.fromJson({
          ...json,
          'id': 'ad_tmp',
          'createdAt': DateTime.now().toIso8601String(),
        });
      } catch (_) {
        throw ApiException(400, 'Invalid ad payload.');
      }

      final targetUrl = _httpsUrl(submitted.targetUrl);
      if (targetUrl == null) throw ApiException(400, 'targetUrl must be a valid https:// URL.');
      if (submitted.title.trim().isEmpty || submitted.sponsorName.trim().isEmpty) {
        throw ApiException(400, 'title and sponsorName are required.');
      }

      final autoApprove = container.config.isDevelopment || user.role == 'admin';
      final rand = Random.secure();
      // Built from scratch (not copyWith) so unsafe optional URLs are dropped.
      final ad = SponsoredAd(
        id: 'ad_${DateTime.now().millisecondsSinceEpoch}_${rand.nextInt(1 << 32).toRadixString(36)}',
        title: _clip(submitted.title, 90),
        description: _clip(submitted.description, 300),
        sponsorName: _clip(submitted.sponsorName, 60),
        callToAction: _clip(submitted.callToAction, 24),
        placement: submitted.placement,
        format: submitted.format,
        targetCategory: _clip(submitted.targetCategory, 30),
        sponsorLogoUrl: _httpsUrl(submitted.sponsorLogoUrl),
        imageUrl: _httpsUrl(submitted.imageUrl),
        targetUrl: targetUrl,
        dailyBudget: submitted.dailyBudget.clamp(0, 100000).toDouble(),
        impressions: 0,
        clicks: 0,
        isActive: autoApprove,
        createdAt: DateTime.now(),
      );
      container.newsRepository.createSponsoredAd(ad, submittedBy: user.id);

      return Response.json(
        statusCode: 201,
        body: {
          'message': autoApprove
              ? 'Ad campaign registered successfully'
              : 'Ad campaign submitted for review',
          'status': autoApprove ? 'active' : 'pending_review',
          'ad': ad.toJson(),
        },
      );

    // PUT: approve or pause a campaign (admin only).
    case HttpMethod.put:
      requireAdmin(context);
      final json = await readJsonBody(context);
      final id = optString(json, 'id');
      final isActive = json['isActive'];
      if (id == null || isActive is! bool) throw ApiException(400, 'id and isActive are required.');
      final updated = container.newsRepository.setAdActive(id, isActive: isActive);
      if (updated == null) throw ApiException(404, 'Ad not found.');
      return Response.json(body: {'ad': updated.toJson()});

    default:
      return methodNotAllowed(['GET', 'POST', 'PUT']);
  }
}

String _clip(String s, int max) {
  final t = s.trim();
  return t.length > max ? t.substring(0, max) : t;
}

String? _httpsUrl(String? url) {
  if (url == null) return null;
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
  return uri.toString();
}
