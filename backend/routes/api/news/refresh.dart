import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Operational endpoint: forces an immediate feed poll. Requires an admin
/// account or `X-Admin-Token: $READMORE_ADMIN_TOKEN`. Feeds are polled
/// automatically every 15 minutes regardless.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);
  requireAdmin(context);

  final repo = context.read<AppContainer>().newsRepository;
  final newArticlesCount = await repo.refreshAllFeeds();

  return Response.json(
    body: {
      'message': 'Feeds refreshed successfully',
      'newArticlesIngested': newArticlesCount,
      'totalArticlesInStore': repo.articleCount,
    },
  );
}
