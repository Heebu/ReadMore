import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// DELETE /api/comments?id=<commentId>: authors delete their own comments;
/// moderators may delete any.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.delete) return methodNotAllowed(['DELETE']);
  final user = requireUser(context);
  final id = context.request.uri.queryParameters['id']?.trim() ?? '';
  if (id.isEmpty) throw ApiException(400, 'id is required.');

  final bool deleted;
  try {
    deleted = context
        .read<AppContainer>()
        .newsRepository
        .deleteComment(id, userId: user.id, isModerator: user.role == 'admin');
  } on StateError {
    throw ApiException(403, 'You can only delete your own comments.');
  }
  if (!deleted) throw ApiException(404, 'Comment not found.');
  return Response.json(body: {'message': 'Comment deleted', 'commentId': id});
}
