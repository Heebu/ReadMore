import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);

  final json = await readJsonBody(context);
  final email = optString(json, 'email');
  final password = optString(json, 'password');
  if (email == null || email.trim().isEmpty || password == null || password.isEmpty) {
    throw ApiException(400, 'Email and password are required.');
  }

  final result = await context.read<AppContainer>().authService.login(email: email, password: password);
  return Response.json(body: {'token': result.token, 'user': result.user.toJson()});
}
