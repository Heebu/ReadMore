import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

const _reasons = {'spam', 'abuse', 'other'};

/// POST /api/comments/report {commentId, reason}. A comment reported by
/// several different readers is hidden until a moderator reviews it.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);
  final user = requireUser(context);
  final json = await readJsonBody(context);
  final commentId = optString(json, 'commentId')?.trim() ?? '';
  if (commentId.isEmpty) throw ApiException(400, 'commentId is required.');
  final reason = (optString(json, 'reason') ?? 'other').toLowerCase();
  if (!_reasons.contains(reason)) throw ApiException(400, 'reason must be one of spam, abuse or other.');

  final bool? hidden;
  try {
    hidden = context.read<AppContainer>().newsRepository.reportComment(commentId, userId: user.id, reason: reason);
  } on StateError {
    throw ApiException(400, 'You cannot report your own comment.');
  }
  if (hidden == null) throw ApiException(404, 'Comment not found.');
  return Response.json(
    body: {
      'message': 'Thanks, our moderators will review this comment.',
      'commentId': commentId,
      'hidden': hidden,
    },
  );
}
