import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

/// Current weather and a 3-day outlook from Open-Meteo. 503 when unavailable;
/// the server never substitutes made-up readings.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) return methodNotAllowed(['GET']);

  final params = context.request.uri.queryParameters;
  final lat = double.tryParse(params['lat'] ?? '');
  final lng = double.tryParse(params['lng'] ?? '');
  final result = await context
      .read<AppContainer>()
      .widgetService
      .getWeather(city: params['city'], lat: lat, lng: lng);

  if (result == null) {
    return Response.json(
      statusCode: 503,
      headers: {'Cache-Control': 'no-store'},
      body: {'error': 'Weather is unavailable right now.', 'weather': null},
    );
  }
  return Response.json(
    headers: {'Cache-Control': 'public, max-age=300'},
    body: {
      'weather': result.weather.toJson(),
      'source': WidgetService.weatherSource,
      'attributionUrl': WidgetService.weatherAttributionUrl,
      'asOf': result.asOf.toIso8601String(),
    },
  );
}
