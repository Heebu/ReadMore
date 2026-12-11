import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Google sign-in. Requires a Google Identity Services ID token issued for
/// this server's `GOOGLE_CLIENT_ID`. In development without a client ID, a
/// demo sign-in without a token is allowed.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);

  final json = await readJsonBody(context);
  final result = await context.read<AppContainer>().authService.verifyAndLoginWithGoogle(
        idToken: optString(json, 'idToken'),
        email: optString(json, 'email'),
        displayName: optString(json, 'displayName'),
        avatarUrl: optString(json, 'avatarUrl'),
      );

  return Response.json(
    body: {
      'token': result.token,
      'user': result.user.toJson(),
      'verifiedByGoogle': result.verifiedByGoogle,
    },
  );
}
