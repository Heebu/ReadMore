import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Ad review queue (admin only).
/// GET ?status=pending|approved|rejected|paused: campaigns with review state.
/// PUT {id, status}: approve, reject, pause. Only approved campaigns are served.
Future<Response> onRequest(RequestContext context) async {
  requireAdmin(context);
  final repo = context.read<AppContainer>().newsRepository;

  switch (context.request.method) {
    case HttpMethod.get:
      final status = context.request.uri.queryParameters['status'];
      if (status != null && !NewsRepository.adReviewStatuses.contains(status)) {
        throw ApiException(400, 'status must be pending, approved, rejected or paused.');
      }
      final queue = repo.adReviewQueue(status: status);
      return Response.json(
        body: {
          'count': queue.length,
          'ads': [
            for (final e in queue) {...e.ad.toJson(), 'reviewStatus': e.status, 'submittedBy': e.submittedBy},
          ],
        },
      );
    case HttpMethod.put:
      final json = await readJsonBody(context);
      final id = optString(json, 'id');
      final status = optString(json, 'status');
      if (id == null || status == null || !NewsRepository.adReviewStatuses.contains(status) || status == 'pending') {
        throw ApiException(400, 'id and status (approved, rejected or paused) are required.');
      }
      final updated = repo.reviewAd(id, status);
      if (updated == null) throw ApiException(404, 'Ad not found.');
      return Response.json(body: {'ad': {...updated.toJson(), 'reviewStatus': status}});
    default:
      return methodNotAllowed(['GET', 'PUT']);
  }
}
