import 'package:dart_frog/dart_frog.dart';
import 'package:news_models/news_models.dart';
import '../container.dart';

/// Reads `Authorization: Bearer <token>` and provides the signed-in [User]
/// (or null) to routes. Tokens issued before a password change are rejected.
Middleware authMiddleware() {
  return (handler) {
    return (context) async {
      final authHeader = context.request.headers['authorization'];
      User? authenticatedUser;

      if (authHeader != null && authHeader.toLowerCase().startsWith('bearer ')) {
        final token = authHeader.substring(7).trim();
        authenticatedUser = context.read<AppContainer>().authService.authenticate(token);
      }

      return handler(context.provide<User?>(() => authenticatedUser));
    };
  };
}
