import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:news_models/news_models.dart';

const _maxCommentLength = 2000;

Future<Response> onRequest(RequestContext context, String id) async {
  final container = context.read<AppContainer>();
  final repo = container.newsRepository;

  if (context.request.method == HttpMethod.get) {
    final user = context.read<User?>();
    final comments = repo.getComments(id, viewerId: user?.id, viewerIsModerator: user?.role == 'admin');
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
    final rejected = container.commentFilter.check(text, previousText: repo.lastCommentTextBy(user.id));
    if (rejected != null) throw ApiException(422, rejected);

    final comment = repo.addComment(
      id,
      author: user.displayName,
      // Empty means "show initials"; no third-party avatar service is called.
      avatarUrl: user.avatarUrl ?? '',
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
