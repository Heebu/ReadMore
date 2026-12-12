import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Delayed market quotes from public data providers. `markets` is empty when
/// no provider answered; prices are never made up.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) return methodNotAllowed(['GET']);

  final sector = context.request.uri.queryParameters['sector'];
  final result = await context.read<AppContainer>().widgetService.getMarkets(sector: sector);

  return Response.json(
    headers: {'Cache-Control': 'public, max-age=60'},
    body: {
      'sector': sector ?? 'All',
      'count': result.markets.length,
      'markets': result.markets.map((m) => m.toJson()).toList(),
      'asOf': result.asOf?.toIso8601String(),
      'delayed': true,
      'sources': result.sources,
    },
  );
}
