import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:news_models/news_models.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);

  final user = context.read<User?>();
  final json = await readJsonBody(context);

  final articleId = optString(json, 'articleId');
  final typeStr = optString(json, 'type');
  if (articleId == null || typeStr == null) {
    throw ApiException(400, 'Missing articleId or type.');
  }
  final type = InteractionType.values.where((t) => t.name == typeStr).firstOrNull;
  if (type == null) throw ApiException(400, 'Unknown interaction type "$typeStr".');

  final dwell = json['dwellTimeSeconds'];
  final dwellTimeSeconds = (dwell is num ? dwell.toInt() : 0).clamp(0, 6 * 60 * 60);

  // Anonymous readers are namespaced so a guest ID can never target an account.
  final guestId = (optString(json, 'guestId') ?? '').replaceAll(RegExp('[^A-Za-z0-9_-]'), '');
  final userId = user?.id ??
      (guestId.isEmpty ? 'guest' : 'guest:${guestId.length > 64 ? guestId.substring(0, 64) : guestId}');

  final updatedUser = context.read<AppContainer>().engagementService.recordInteraction(
        userId: userId,
        articleId: articleId,
        type: type,
        dwellTimeSeconds: dwellTimeSeconds,
      );

  return Response.json(
    body: {
      'message': 'Interaction logged',
      'articleId': articleId,
      'type': type.name,
      'dwellTimeSeconds': dwellTimeSeconds,
      // Only ever the caller's own profile.
      if (user != null && updatedUser != null) 'user': updatedUser.toJson(),
    },
  );
}
