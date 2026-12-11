import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);

  final json = await readJsonBody(context);
  final email = optString(json, 'email');
  final code = optString(json, 'code') ?? optString(json, 'token');
  final newPassword = optString(json, 'newPassword');

  if (email == null || email.trim().isEmpty || code == null || code.trim().isEmpty || newPassword == null) {
    throw ApiException(400, 'Email, reset code and new password are required.');
  }

  await context.read<AppContainer>().authService.resetPassword(
        email: email,
        code: code,
        newPassword: newPassword,
      );

  return Response.json(body: {'message': 'Password reset successfully. You can now sign in.'});
}
