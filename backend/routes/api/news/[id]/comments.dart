import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:news_models/news_models.dart';

const _maxCommentLength = 2000;

Future<Response> onRequest(RequestContext context, String id) async {
  final repo = context.read<AppContainer>().newsRepository;

  if (context.request.method == HttpMethod.get) {
    final user = context.read<User?>();
    final comments = repo.getComments(id, viewerId: user?.id);
    return Response.json(
      body: {
        'articleId': id,
        'count': comments.length,
        'comments': comments.map((c) => c.toJson()).toList(),
      },
    );
  }

  if (context.request.method == HttpMethod.post) {
    // Comments are posted under the reader's own account name; author and
    // avatar cannot be chosen by the client.
    final user = requireUser(context);
    if (repo.getArticleById(id) == null) throw ApiException(404, 'Article not found.');

    final json = await readJsonBody(context);
    final text = (optString(json, 'text') ?? '').trim();
    if (text.isEmpty) throw ApiException(400, 'Comment text cannot be empty.');
    if (text.length > _maxCommentLength) {
      throw ApiException(400, 'Comments are limited to $_maxCommentLength characters.');
    }

    final comment = repo.addComment(
      id,
      author: user.displayName,
      avatarUrl: user.avatarUrl ??
          'https://ui-avatars.com/api/?background=111111&color=ffffff&name=${Uri.encodeComponent(user.displayName)}',
      text: text,
      userId: user.id,
    );

    return Response.json(
      statusCode: 201,
      body: {'message': 'Comment posted successfully', 'comment': comment.toJson()},
    );
  }

  return methodNotAllowed(['GET', 'POST']);
}
