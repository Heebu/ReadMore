import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Changes the password and returns a fresh token; every other session is
/// signed out.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);
  final user = requireUser(context);

  final json = await readJsonBody(context);
  final newPassword = optString(json, 'newPassword');
  if (newPassword == null || newPassword.isEmpty) {
    throw ApiException(400, 'New password is required.');
  }

  final auth = context.read<AppContainer>().authService;
  await auth.changePassword(
    userId: user.id,
    currentPassword: optString(json, 'currentPassword') ?? '',
    newPassword: newPassword,
  );

  return Response.json(
    body: {
      'message': 'Password updated successfully.',
      'token': auth.generateToken(auth.getUserById(user.id) ?? user),
    },
  );
}
