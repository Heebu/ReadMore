import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

// Applied outermost-last: request log → CORS → security headers → errors → rate limit →
// container → auth → route.
Handler middleware(Handler handler) {
  return handler
      .use(authMiddleware())
      .use(rateLimitMiddleware())
      .use(errorHandlingMiddleware())
      .use(securityHeadersMiddleware())
      .use(corsMiddleware())
      .use(requestLoggingMiddleware())
      .use(provider<AppContainer>((_) => AppContainer.instance));
}
