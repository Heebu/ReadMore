import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Issues a reset code. The response is identical whether or not the account
/// exists. The code is delivered out of band (email); in development it is
/// also returned as `devResetCode` so the flow can be tested.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);

  final json = await readJsonBody(context);
  final email = optString(json, 'email');
  if (email == null || email.trim().isEmpty) {
    throw ApiException(400, 'Email address is required.');
  }

  final container = context.read<AppContainer>();
  final code = container.authService.requestPasswordReset(email);
  // TODO(email): send `code` with the transactional email provider.

  return Response.json(
    body: {
      'message': 'If an account exists for that email, a 6-digit reset code has been sent. '
          'It is valid for 15 minutes.',
      if (container.config.exposeResetCodes && code != null) 'devResetCode': code,
    },
  );
}
