import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

final _startedAt = DateTime.now().toUtc();

/// Liveness/readiness probe for load balancers and uptime monitors.
/// 200 when the database answers; 503 otherwise. `feeds` reports how fresh
/// ingestion is but does not fail the check (feeds can be down upstream).
Response onRequest(RequestContext context) {
  final container = context.read<AppContainer>();
  final repo = container.newsRepository;

  var dbOk = true;
  try {
    container.db.db.select('SELECT 1');
  } catch (_) {
    dbOk = false;
  }

  final last = repo.lastIngestAt;
  final now = DateTime.now().toUtc();
  return Response.json(
    statusCode: dbOk ? 200 : 503,
    headers: {'Cache-Control': 'no-store'},
    body: {
      'status': dbOk ? 'ok' : 'degraded',
      'database': dbOk ? 'ok' : 'error',
      'articles': repo.articleCount,
      'feeds': {
        'lastIngestAt': last?.toIso8601String(),
        'feedsAnswering': repo.lastIngestFeedsOk,
        'stale': last == null || now.difference(last) > const Duration(minutes: 45),
      },
      'uptimeSeconds': now.difference(_startedAt).inSeconds,
    },
  );
}
