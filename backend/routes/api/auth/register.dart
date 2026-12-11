import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);

  final json = await readJsonBody(context);
  final email = optString(json, 'email');
  final password = optString(json, 'password');
  final displayName = optString(json, 'displayName') ?? '';
  if (email == null || email.trim().isEmpty || password == null) {
    throw ApiException(400, 'Email and password are required.');
  }

  final auth = context.read<AppContainer>().authService;
  final user = await auth.register(
    email: email,
    password: password,
    displayName: displayName,
    avatarUrl: optString(json, 'avatarUrl'),
  );

  return Response.json(
    statusCode: 201,
    body: {
      'message': 'User registered successfully',
      'token': auth.generateToken(user),
      'user': user.toJson(),
    },
  );
}
