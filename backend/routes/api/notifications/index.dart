import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:news_models/news_models.dart';

/// Breaking-news alerts. Signed-in readers get their own read state;
/// guests keep read state on their device.
Future<Response> onRequest(RequestContext context) async {
  final container = context.read<AppContainer>();
  final repo = container.newsRepository;
  final user = context.read<User?>();

  if (context.request.method == HttpMethod.get) {
    final readIds = user == null ? const <String>{} : container.db.getReadNotificationIds(user.id);
    final list = repo.getNotifications(readIds: readIds);
    return Response.json(
      body: {
        'count': list.length,
        'unread': list.where((n) => !n.isRead).length,
        'notifications': list.map((n) => n.toJson()).toList(),
      },
    );
  }

  if (context.request.method == HttpMethod.post) {
    final json = await readJsonBody(context);
    final id = optString(json, 'id');
    final all = json['all'] == true;
    if (id == null && !all) throw ApiException(400, 'Send "id" or "all": true.');
    if (user == null) {
      // Guests: nothing is stored server-side.
      return Response.json(body: {'message': 'Marked as read'});
    }
    final ids = all ? repo.getNotifications(limit: 100).map((n) => n.id) : [id!];
    container.db.markNotificationsRead(user.id, ids);
    return Response.json(body: {'message': all ? 'All notifications marked as read' : 'Marked as read'});
  }

  return methodNotAllowed(['GET', 'POST']);
}
