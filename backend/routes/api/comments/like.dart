import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Toggles the signed-in reader's like on a comment.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);
  final user = requireUser(context);

  final json = await readJsonBody(context);
  final commentId = optString(json, 'commentId');
  if (commentId == null || commentId.isEmpty) throw ApiException(400, 'commentId is required.');

  final result = context.read<AppContainer>().newsRepository.toggleCommentLike(commentId, userId: user.id);
  if (result == null) throw ApiException(404, 'Comment not found.');

  return Response.json(
    body: {
      'commentId': commentId,
      'isLiked': result.isLiked,
      'likes': result.likes,
      'message': result.isLiked ? 'Comment liked' : 'Comment unliked',
    },
  );
}
