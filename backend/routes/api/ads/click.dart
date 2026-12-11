import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed(['POST']);

  final json = await readJsonBody(context);
  final adId = optString(json, 'adId');
  if (adId == null || adId.isEmpty) throw ApiException(400, 'adId is required.');

  final container = context.read<AppContainer>();
  // Count at most one click per ad per visitor per 30 minutes.
  final ip = clientIp(context, container.config);
  final duplicate = globalRateLimiter.hit('adclick|$adId|$ip', 1, const Duration(minutes: 30)) != null;
  if (!duplicate) container.newsRepository.recordAdClick(adId);

  return Response.json(body: {'adId': adId, 'status': duplicate ? 'duplicate' : 'recorded'});
}
