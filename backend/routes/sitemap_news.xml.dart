import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Response onRequest(RequestContext context) {
  if (context.request.method != HttpMethod.get && context.request.method != HttpMethod.head) {
    return methodNotAllowed(['GET']);
  }
  return cacheableResponse(
    context,
    body: context.read<AppContainer>().seoService.generateGoogleNewsSitemap(),
    contentType: 'application/xml; charset=utf-8',
    maxAgeSeconds: 900,
  );
}
