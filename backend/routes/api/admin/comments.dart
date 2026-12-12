import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Moderation queue (admin only).
/// GET: reported or hidden comments. PUT {id, hidden}: hide or restore
/// (restoring clears its reports). Deleting uses DELETE /api/comments?id=.
Future<Response> onRequest(RequestContext context) async {
  requireAdmin(context);
  final repo = context.read<AppContainer>().newsRepository;

  switch (context.request.method) {
    case HttpMethod.get:
      final queue = repo.moderationQueue();
      return Response.json(body: {'count': queue.length, 'comments': queue});
    case HttpMethod.put:
      final json = await readJsonBody(context);
      final id = optString(json, 'id');
      final hidden = json['hidden'];
      if (id == null || hidden is! bool) throw ApiException(400, 'id and hidden are required.');
      if (!repo.setCommentHidden(id, hidden: hidden)) throw ApiException(404, 'Comment not found.');
      return Response.json(body: {'message': hidden ? 'Comment hidden' : 'Comment restored', 'id': id});
    default:
      return methodNotAllowed(['GET', 'PUT']);
  }
}
