import 'dart:convert';

import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:mocktail/mocktail.dart';
import 'package:news_models/news_models.dart';
import 'package:test/test.dart';

import '../../routes/api/ads/index.dart' as ads;
import '../../routes/api/auth/forgot_password.dart' as forgot;
import '../../routes/api/auth/google.dart' as google;
import '../../routes/api/comments/like.dart' as like;
import '../../routes/api/news/[id]/comments.dart' as comments;
import '../../routes/api/news/refresh.dart' as refresh;
import '../../routes/api/user/interaction.dart' as interaction;
import '../../routes/api/user/subscription.dart' as subscription;
import '../../routes/news/[category]/[permalink].dart' as story;
import '../../routes/rss/[category].xml.dart' as rss;

class _Ctx extends Mock implements RequestContext {}

AppContainer _container({bool development = false}) => AppContainer.create(
      config: development
          ? AppConfig.development()
          : AppConfig(
              isDevelopment: false,
              jwtSecret: 's' * 40,
              publicBaseUrl: 'https://readmore.news',
              webAppUrl: 'https://readmore.news',
              allowedOrigins: const ['https://readmore.news'],
              adminToken: 'admin-secret',
            ),
      db: DatabaseService.inMemory(),
      startPolling: false,
    );

RequestContext _ctx(
  AppContainer c,
  Request request, {
  User? user,
}) {
  final ctx = _Ctx();
  when(() => ctx.request).thenReturn(request);
  when(() => ctx.read<AppContainer>()).thenReturn(c);
  when(() => ctx.read<User?>()).thenReturn(user);
  return ctx;
}

Future<Response> _run(Handler h, RequestContext ctx) async => errorHandlingMiddleware()(h)(ctx);

Request _post(String path, Object body, {Map<String, String>? headers}) =>
    Request.post(Uri.parse('http://localhost$path'), body: jsonEncode(body), headers: headers);

Future<Map<String, dynamic>> _json(Response r) async => jsonDecode(await r.body()) as Map<String, dynamic>;

void main() {
  late AppContainer prod;
  late User reader;

  setUp(() async {
    prod = _container();
    reader = await prod.authService.register(
      email: 'reader@example.com',
      password: 'Reader pass 123',
      displayName: 'Reader',
    );
    prod.newsRepository.addArticles([
      Article(
        id: 'a1',
        title: 'A real story',
        slug: 'a-real-story',
        summary: 'Summary',
        originalUrl: 'https://techcrunch.com/a1',
        source: const NewsSource(id: 'techcrunch', name: 'TechCrunch', slug: 'tc', domain: 'techcrunch.com'),
        category: 'tech',
        publishedAt: DateTime.now().subtract(const Duration(hours: 1)),
        readTimeMinutes: 2,
      ),
    ]);
  });

  test('Google sign-in without a token is refused in production', () async {
    final r = await _run(google.onRequest, _ctx(prod, _post('/api/auth/google', {'email': 'reader@example.com'})));
    expect(r.statusCode, 401);
    expect((await _json(r)).containsKey('token'), isFalse);
  });

  test('forgot password answers the same for unknown accounts and never leaks the code', () async {
    final known = await _run(forgot.onRequest, _ctx(prod, _post('/api/auth/forgot_password', {'email': 'reader@example.com'})));
    final unknown = await _run(forgot.onRequest, _ctx(prod, _post('/api/auth/forgot_password', {'email': 'ghost@example.com'})));
    expect(known.statusCode, 200);
    expect(unknown.statusCode, 200);
    final a = await _json(known);
    final b = await _json(unknown);
    expect(a['message'], b['message']);
    expect(a.containsKey('devResetCode'), isFalse);
  });

  test('forgot password exposes the code only in development', () async {
    final dev = _container(development: true);
    await dev.authService.register(email: 'd@example.com', password: 'Dev pass 1234', displayName: 'D');
    final r = await _run(forgot.onRequest, _ctx(dev, _post('/api/auth/forgot_password', {'email': 'd@example.com'})));
    expect((await _json(r))['devResetCode'], isA<String>());
  });

  test('posting a comment requires sign-in and uses the account name', () async {
    final anon = await _run(
      (c) => comments.onRequest(c, 'a1'),
      _ctx(prod, _post('/api/news/a1/comments', {'text': 'hi', 'author': 'Editor-in-Chief'})),
    );
    expect(anon.statusCode, 401);

    final signedIn = await _run(
      (c) => comments.onRequest(c, 'a1'),
      _ctx(prod, _post('/api/news/a1/comments', {'text': 'hi', 'author': 'Editor-in-Chief'}), user: reader),
    );
    expect(signedIn.statusCode, 201);
    expect(((await _json(signedIn))['comment'] as Map)['author'], 'Reader');
  });

  test('overlong comments and malformed JSON are 400s', () async {
    final long = await _run(
      (c) => comments.onRequest(c, 'a1'),
      _ctx(prod, _post('/api/news/a1/comments', {'text': 'x' * 2001}), user: reader),
    );
    expect(long.statusCode, 400);

    final bad = await _run(
      (c) => comments.onRequest(c, 'a1'),
      _ctx(prod, Request.post(Uri.parse('http://localhost/api/news/a1/comments'), body: '{nope'), user: reader),
    );
    expect(bad.statusCode, 400);
  });

  test('liking a comment requires sign-in', () async {
    final r = await _run(like.onRequest, _ctx(prod, _post('/api/comments/like', {'commentId': 'x'})));
    expect(r.statusCode, 401);
  });

  test('ad campaigns require sign-in, reset stats and wait for review in production', () async {
    final payload = {
      'title': 'Buy things',
      'description': 'Great things',
      'sponsorName': 'Acme',
      'targetUrl': 'https://acme.example/buy',
      'placement': 'sidebarRectangle',
      'impressions': 999999,
      'clicks': 999999,
      'isActive': true,
    };
    final anon = await _run(ads.onRequest, _ctx(prod, _post('/api/ads', payload)));
    expect(anon.statusCode, 401);

    final r = await _run(ads.onRequest, _ctx(prod, _post('/api/ads', payload), user: reader));
    expect(r.statusCode, 201);
    final ad = (await _json(r))['ad'] as Map<String, dynamic>;
    expect(ad['impressions'], 0);
    expect(ad['clicks'], 0);
    expect(ad['isActive'], isFalse);

    final insecure = await _run(
      ads.onRequest,
      _ctx(prod, _post('/api/ads', {...payload, 'targetUrl': 'javascript:alert(1)'}), user: reader),
    );
    expect(insecure.statusCode, 400);
  });

  test('Pro upgrades are refused in production until billing exists', () async {
    final r = await _run(subscription.onRequest, _ctx(prod, _post('/api/user/subscription', {'plan': 'annual'}), user: reader));
    expect(r.statusCode, 501);
    expect(prod.authService.getUserById(reader.id)!.isPro, isFalse);
  });

  test('feed refresh requires admin access', () async {
    final anon = await _run(refresh.onRequest, _ctx(prod, _post('/api/news/refresh', {})));
    expect(anon.statusCode, 403);
    final signedIn = await _run(refresh.onRequest, _ctx(prod, _post('/api/news/refresh', {}), user: reader));
    expect(signedIn.statusCode, 403);
  });

  test('a guest ID can never read or modify another account', () async {
    final r = await _run(
      interaction.onRequest,
      _ctx(prod, _post('/api/user/interaction', {'articleId': 'a1', 'type': 'click', 'guestId': reader.id})),
    );
    expect(r.statusCode, 200);
    expect((await _json(r)).containsKey('user'), isFalse);
    expect(prod.authService.getUserById(reader.id)!.articlesReadCount, 0);
  });

  test('unknown RSS sections are 404', () async {
    final r = await _run(
      (c) => rss.onRequest(c, 'nonsense.xml'),
      _ctx(prod, Request.get(Uri.parse('http://localhost/rss/nonsense.xml'))),
    );
    expect(r.statusCode, 404);
  });

  test('RSS answers If-None-Match with 304', () async {
    final first = await _run(
      (c) => rss.onRequest(c, 'tech.xml'),
      _ctx(prod, Request.get(Uri.parse('http://localhost/rss/tech.xml'))),
    );
    final etag = first.headers['etag']!;
    final second = await _run(
      (c) => rss.onRequest(c, 'tech.xml'),
      _ctx(prod, Request.get(Uri.parse('http://localhost/rss/tech.xml'), headers: {'If-None-Match': etag})),
    );
    expect(second.statusCode, 304);
  });

  test('story permalinks serve HTML and non-canonical paths redirect', () async {
    final ok = await _run(
      (c) => story.onRequest(c, 'tech', 'a-real-story-a1'),
      _ctx(prod, Request.get(Uri.parse('http://localhost/news/tech/a-real-story-a1'))),
    );
    expect(ok.statusCode, 200);
    expect(ok.headers['content-type'], contains('text/html'));
    expect(await ok.body(), contains('Read the full story at TechCrunch'));

    final moved = await _run(
      (c) => story.onRequest(c, 'business', 'a-real-story-a1'),
      _ctx(prod, Request.get(Uri.parse('http://localhost/news/business/a-real-story-a1'))),
    );
    expect(moved.statusCode, 301);
    expect(moved.headers['location'], 'https://readmore.news/news/tech/a-real-story-a1');
  });
}
