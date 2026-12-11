import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);
  final user = requireUser(context);

  // Throws 403 when a free account tries to turn ad-free on.
  final updatedUser = context.read<AppContainer>().authService.toggleAdFree(user.id);

  return Response.json(
    body: {
      'message': 'Ad-free preference updated',
      'adFreeEnabled': updatedUser.adFreeEnabled,
      'user': updatedUser.toJson(),
    },
  );
}
