import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  final container = context.read<AppContainer>();

  if (context.request.method == HttpMethod.get) {
    final list = container.newsRepository.getNotifications();
    return Response.json(
      body: {
        'count': list.length,
        'notifications': list.map((n) => n.toJson()).toList(),
      },
    );
  }

  if (context.request.method == HttpMethod.post) {
    // Notifications are site-wide broadcasts, so read state belongs to each
    // reader's device. Acknowledge without changing what everyone else sees.
    final json = await readJsonBody(context);
    optString(json, 'id');
    return Response.json(body: {'message': 'Marked as read'});
  }

  return methodNotAllowed(['GET', 'POST']);
}
