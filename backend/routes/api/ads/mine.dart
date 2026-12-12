import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /api/ads/mine: the signed-in advertiser's campaigns and review state.
Response onRequest(RequestContext context) {
  if (context.request.method != HttpMethod.get) return methodNotAllowed(['GET']);
  final user = requireUser(context);
  final mine = context.read<AppContainer>().newsRepository.adsSubmittedBy(user.id);
  return Response.json(
    body: {
      'count': mine.length,
      'ads': [for (final e in mine) {...e.ad.toJson(), 'reviewStatus': e.status}],
    },
  );
}
