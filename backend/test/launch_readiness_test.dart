import 'dart:convert';

import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';
import 'package:news_models/news_models.dart';
import 'package:test/test.dart';

import '../routes/api/admin/ads.dart' as admin_ads;
import '../routes/api/admin/comments.dart' as admin_comments;
import '../routes/api/ads/index.dart' as ads;
import '../routes/api/ads/mine.dart' as my_ads;
import '../routes/api/comments/index.dart' as delete_comment;
import '../routes/api/comments/report.dart' as report;
import '../routes/api/news/[id]/comments.dart' as comments;
import '../routes/api/notifications/index.dart' as notifications;
import '../routes/api/widgets/markets.dart' as markets_route;
import '../routes/api/widgets/weather.dart' as weather_route;
import '../routes/healthz.dart' as healthz;

class _Ctx extends Mock implements RequestContext {}

AppContainer _container({WidgetService? widgets}) => AppContainer.create(
      widgetService: widgets,
      config: AppConfig(
        isDevelopment: false,
        jwtSecret: 's' * 40,
        publicBaseUrl: 'https://readmore.news',
        webAppUrl: 'https://readmore.news',
        allowedOrigins: const ['https://readmore.news'],
        adminToken: 'admin-secret',
        passwordIterations: 1000,
      ),
      db: DatabaseService.inMemory(),
      startPolling: false,
    );

RequestContext _ctx(AppContainer c, Request request, {User? user}) {
  final ctx = _Ctx();
  when(() => ctx.request).thenReturn(request);
  when(() => ctx.read<AppContainer>()).thenReturn(c);
  when(() => ctx.read<User?>()).thenReturn(user);
  return ctx;
}

Future<Response> _run(Handler h, RequestContext ctx) async => errorHandlingMiddleware()(h)(ctx);

Request _req(String method, String path, {Object? body, Map<String, String>? headers}) => Request(
      method,
      Uri.parse('http://localhost$path'),
      body: body == null ? null : jsonEncode(body),
      headers: headers,
    );

Future<Map<String, dynamic>> _json(Response r) async => jsonDecode(await r.body()) as Map<String, dynamic>;

const _admin = {'x-admin-token': 'admin-secret'};

Article _story(String id, {bool breaking = false, Duration age = const Duration(hours: 1)}) => Article(
      id: id,
      title: 'Story $id',
      slug: 'story-$id',
      summary: 'Summary',
      originalUrl: 'https://publisher.example/$id',
      source: const NewsSource(id: 'pub', name: 'Publisher', slug: 'pub', domain: 'publisher.example'),
      category: 'tech',
      publishedAt: DateTime.now().subtract(age),
      readTimeMinutes: 2,
      isBreaking: breaking,
    );

void main() {
  group('real widget data', () {
    http.Response jsonRes(Object body) =>
        http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});

    test('weather comes from Open-Meteo and is cached', () async {
      var forecastCalls = 0;
      final client = MockClient((req) async {
        switch (req.url.host) {
          case 'geocoding-api.open-meteo.com':
            return jsonRes({
              'results': [
                {'name': 'Lagos', 'latitude': 6.45, 'longitude': 3.39, 'country_code': 'NG'},
              ],
            });
          case 'api.open-meteo.com':
            forecastCalls++;
            return jsonRes({
              'current': {
                'time': '2026-12-11T14:00',
                'temperature_2m': 31.2,
                'relative_humidity_2m': 70,
                'weather_code': 2,
                'wind_speed_10m': 11.5,
                'is_day': 1,
              },
              'daily': {
                'time': ['2026-12-11', '2026-12-12', '2026-12-13', '2026-12-14'],
                'weather_code': [2, 61, 0, 95],
                'temperature_2m_max': [32, 30, 33, 29],
              },
            });
          case 'air-quality-api.open-meteo.com':
            return jsonRes({
              'current': {'us_aqi': 57},
            });
        }
        return http.Response('no', 404);
      });
      final svc = WidgetService(httpClient: client);

      final r = await svc.getWeather(city: 'Lagos');
      expect(r, isNotNull);
      final w = r!.weather;
      expect(w.city, 'Lagos');
      expect(w.country, 'NG');
      expect(w.temperatureC, 31.2);
      expect(w.condition, 'Partly Cloudy');
      expect(w.airQualityIndex, 57);
      expect(w.stationCode, isEmpty);
      expect(w.forecast.map((f) => f.day), ['Sat', 'Sun', 'Mon']);
      expect(w.forecast.first.condition, 'Rain');

      await svc.getWeather(city: 'lagos');
      expect(forecastCalls, 1, reason: 'second call is served from cache');
    });

    test('weather is null (never invented) when the provider fails', () async {
      final svc = WidgetService(httpClient: MockClient((_) async => http.Response('down', 500)));
      expect(await svc.getWeather(city: 'London'), isNull);
    });

    test('markets combine crypto and currencies; equities need a key', () async {
      final client = MockClient((req) async {
        if (req.url.host == 'api.coingecko.com') {
          return jsonRes([
            {
              'id': 'bitcoin',
              'current_price': 46521,
              'price_change_percentage_24h': -3.4,
              'sparkline_in_7d': {
                'price': [47000, 46800, 46521],
              },
            },
          ]);
        }
        if (req.url.host == 'api.frankfurter.dev') {
          return jsonRes({
            'rates': {
              '2026-12-09': {'EUR': 0.92, 'GBP': 0.77, 'JPY': 160.0, 'CAD': 1.40},
              '2026-12-10': {'EUR': 0.9212, 'GBP': 0.768, 'JPY': 161.2, 'CAD': 1.39},
            },
          });
        }
        fail('unexpected call to ${req.url.host}');
      });
      final svc = WidgetService(httpClient: client);

      final all = await svc.getMarkets();
      expect(all.sources, ['CoinGecko', 'Frankfurter']);
      expect(all.asOf, isNotNull);
      final btc = all.markets.firstWhere((m) => m.symbol == 'BTC/USD');
      expect(btc.price, 46521);
      expect(btc.isPositive, isFalse);
      expect(btc.sparkline.last, 46521);
      final eur = all.markets.firstWhere((m) => m.symbol == 'EUR/USD');
      expect(eur.price, closeTo(1 / 0.9212, 0.0001));

      final crypto = await svc.getMarkets(sector: 'Crypto');
      expect(crypto.markets.every((m) => m.sector == 'Crypto'), isTrue);

      final tech = await svc.getMarkets(sector: 'Tech');
      expect(tech.markets, isEmpty, reason: 'no Finnhub key, so no made-up stock prices');
      expect(tech.sources, isEmpty);
    });

    test('routes: weather 503 and empty markets when providers are down', () async {
      final down = WidgetService(httpClient: MockClient((_) async => http.Response('down', 503)));
      final c = _container(widgets: down);
      final ctx = _Ctx();
      when(() => ctx.read<AppContainer>()).thenReturn(c);
      when(() => ctx.read<User?>()).thenReturn(null);

      when(() => ctx.request).thenReturn(_req('GET', '/api/widgets/weather?city=Paris'));
      final w = await _run(weather_route.onRequest, ctx);
      expect(w.statusCode, 503);
      expect((await _json(w))['weather'], isNull);

      when(() => ctx.request).thenReturn(_req('GET', '/api/widgets/markets'));
      final m = await _json(await _run(markets_route.onRequest, ctx));
      expect(m['markets'], isEmpty);
      expect(m['delayed'], isTrue);
    });

    test('shared models no longer invent weather or chart defaults', () {
      final w = WeatherSnapshot.fromJson({
        'city': 'X',
        'country': 'Y',
        'temperatureC': 1,
        'condition': 'Clear',
      });
      expect(w.stationCode, isEmpty);
      expect(w.airQualityIndex, 0);
      expect(w.forecast, isEmpty);
      final m = MarketTickerItem.fromJson({
        'symbol': 'A',
        'name': 'A',
        'price': 1,
        'changePercent': 0,
        'isPositive': true,
      });
      expect(m.sparkline, isEmpty);
    });
  });

  group('comment moderation', () {
    late AppContainer c;
    late User alice;
    late User bob;
    late User carol;
    late User dan;

    Future<User> reg(String name) => c.authService.register(
          email: '$name@example.com',
          password: 'Password $name 1',
          displayName: name,
        );

    Future<String> post(User u, String text) async {
      final r = await _run(
        (ctx) => comments.onRequest(ctx, 'a1'),
        _ctx(c, _req('POST', '/api/news/a1/comments', body: {'text': text}), user: u),
      );
      expect(r.statusCode, 201, reason: await r.body());
      return ((await _json(r))['comment'] as Map<String, dynamic>)['id'] as String;
    }

    setUp(() async {
      c = _container();
      c.newsRepository.addArticles([_story('a1')]);
      alice = await reg('alice');
      bob = await reg('bob');
      carol = await reg('carol');
      dan = await reg('dan');
    });

    test('spam filter rejects with 422 and a reason', () async {
      Future<Response> send(String text) => _run(
            (ctx) => comments.onRequest(ctx, 'a1'),
            _ctx(c, _req('POST', '/api/news/a1/comments', body: {'text': text}), user: alice),
          );
      final links = await send('see http://a.example http://b.example http://c.example');
      expect(links.statusCode, 422);
      expect((await _json(links))['error'], contains('links'));
      expect((await send('Crypto giveaway, double your bitcoin today')).statusCode, 422);
      expect((await send('THIS IS ALL SHOUTING ABOUT THE STORY TODAY')).statusCode, 422);
      expect((await send('Interesting take on the story')).statusCode, 201);
      expect((await send('Interesting take on the story')).statusCode, 422, reason: 'duplicate');
    });

    test('canDelete is set for the author only; others get 403', () async {
      final id = await post(alice, 'My view on this');

      List<dynamic> listFor(User? u) =>
          c.newsRepository.getComments('a1', viewerId: u?.id).map((x) => x.toJson()).toList();
      expect((listFor(alice).single as Map)['canDelete'], isTrue);
      expect((listFor(bob).single as Map)['canDelete'], isFalse);
      expect((listFor(null).single as Map)['canDelete'], isFalse);

      final denied = await _run(
        delete_comment.onRequest,
        _ctx(c, _req('DELETE', '/api/comments?id=$id'), user: bob),
      );
      expect(denied.statusCode, 403);

      final ok = await _run(
        delete_comment.onRequest,
        _ctx(c, _req('DELETE', '/api/comments?id=$id'), user: alice),
      );
      expect(ok.statusCode, 200);
      expect(c.newsRepository.getComments('a1'), isEmpty);
      expect(c.db.getComments('a1'), isEmpty, reason: 'removed from storage too');
    });

    test('three reports hide a comment; moderators can restore it', () async {
      final id = await post(alice, 'Controversial opinion');

      Future<Map<String, dynamic>> rep(User u) async => _json(await _run(
            report.onRequest,
            _ctx(c, _req('POST', '/api/comments/report', body: {'commentId': id, 'reason': 'abuse'}), user: u),
          ));

      final own = await _run(
        report.onRequest,
        _ctx(c, _req('POST', '/api/comments/report', body: {'commentId': id}), user: alice),
      );
      expect(own.statusCode, 400);

      expect((await rep(bob))['hidden'], isFalse);
      expect((await rep(bob))['hidden'], isFalse, reason: 'one report per reader');
      expect((await rep(carol))['hidden'], isFalse);
      expect((await rep(dan))['hidden'], isTrue);
      expect(c.newsRepository.getComments('a1'), isEmpty);

      final noAuth = await _run(admin_comments.onRequest, _ctx(c, _req('GET', '/api/admin/comments'), user: bob));
      expect(noAuth.statusCode, 403);

      final queue = await _json(
        await _run(admin_comments.onRequest, _ctx(c, _req('GET', '/api/admin/comments', headers: _admin))),
      );
      final entry = (queue['comments'] as List).single as Map<String, dynamic>;
      expect(entry['id'], id);
      expect(entry['reports'], 3);
      expect(entry['hidden'], isTrue);

      final restore = await _run(
        admin_comments.onRequest,
        _ctx(c, _req('PUT', '/api/admin/comments', body: {'id': id, 'hidden': false}, headers: _admin)),
      );
      expect(restore.statusCode, 200);
      expect(c.newsRepository.getComments('a1').single.id, id);
      final after = await _json(
        await _run(admin_comments.onRequest, _ctx(c, _req('GET', '/api/admin/comments', headers: _admin))),
      );
      expect(after['comments'], isEmpty, reason: 'restoring clears reports');
    });

    test('moderation state survives a restart', () async {
      final id = await post(alice, 'Persisted comment');
      c.newsRepository.setCommentHidden(id, hidden: true);
      final reopened = NewsRepository(db: c.db, seedDemoContent: false);
      expect(reopened.getComments('a1'), isEmpty);
    });
  });

  group('ad review queue', () {
    test('pending campaigns are listed for admins and only approved ones are served', () async {
      final c = _container();
      final advertiser = await c.authService.register(
        email: 'adv@example.com',
        password: 'Advertiser 123',
        displayName: 'Adv',
      );
      final created = await _run(
        ads.onRequest,
        _ctx(
          c,
          _req('POST', '/api/ads', body: {
            'title': 'Our product',
            'description': 'Something useful',
            'sponsorName': 'Acme',
            'targetUrl': 'https://acme.example',
            'callToAction': 'Learn more',
            'placement': 'feedInline',
            'format': 'native',
            'targetCategory': 'all',
            'dailyBudget': 50,
          }),
          user: advertiser,
        ),
      );
      expect(created.statusCode, 201, reason: await created.body());
      final adId = ((await _json(created))['ad'] as Map<String, dynamic>)['id'] as String;
      expect(c.newsRepository.getSponsoredAds().any((a) => a.id == adId), isFalse);

      final mine = await _json(await _run(my_ads.onRequest, _ctx(c, _req('GET', '/api/ads/mine'), user: advertiser)));
      expect(((mine['ads'] as List).single as Map)['reviewStatus'], 'pending');

      final queue = await _json(
        await _run(admin_ads.onRequest, _ctx(c, _req('GET', '/api/admin/ads?status=pending', headers: _admin))),
      );
      final entry = (queue['ads'] as List).single as Map<String, dynamic>;
      expect(entry['id'], adId);
      expect(entry['submittedBy'], advertiser.id);

      final approve = await _run(
        admin_ads.onRequest,
        _ctx(c, _req('PUT', '/api/admin/ads', body: {'id': adId, 'status': 'approved'}, headers: _admin)),
      );
      expect(approve.statusCode, 200);
      expect(c.newsRepository.getSponsoredAds().any((a) => a.id == adId), isTrue);

      final reloaded = NewsRepository(db: c.db, seedDemoContent: false);
      expect(reloaded.adReviewStatus(adId), 'approved');
      expect(reloaded.adsSubmittedBy(advertiser.id).single.ad.clicks, 0);

      final reject = await _run(
        admin_ads.onRequest,
        _ctx(c, _req('PUT', '/api/admin/ads', body: {'id': adId, 'status': 'rejected'}, headers: _admin)),
      );
      expect(reject.statusCode, 200);
      expect(c.newsRepository.getSponsoredAds().any((a) => a.id == adId), isFalse);
    });
  });

  group('notifications', () {
    test('breaking stories become alerts with per-reader read state', () async {
      final c = _container();
      c.newsRepository.addArticles([
        _story('b1', breaking: true),
        _story('b2', breaking: true, age: const Duration(hours: 2)),
        _story('n1'),
        _story('old', breaking: true, age: const Duration(days: 3)),
      ]);
      final reader = await c.authService.register(
        email: 'r@example.com',
        password: 'Reader pass 1',
        displayName: 'R',
      );

      Future<Map<String, dynamic>> list(User? u) =>
          _run(notifications.onRequest, _ctx(c, _req('GET', '/api/notifications'), user: u)).then(_json);

      final initial = await list(reader);
      final ids = (initial['notifications'] as List).map((n) => (n as Map)['id']).toList();
      expect(ids, ['brk-b1', 'brk-b2']);
      expect(initial['unread'], 2);

      await _run(
        notifications.onRequest,
        _ctx(c, _req('POST', '/api/notifications', body: {'id': 'brk-b1'}), user: reader),
      );
      expect((await list(reader))['unread'], 1);
      expect((await list(null))['unread'], 2, reason: 'one reader does not affect others');

      await _run(
        notifications.onRequest,
        _ctx(c, _req('POST', '/api/notifications', body: {'all': true}), user: reader),
      );
      expect((await list(reader))['unread'], 0);
    });
  });

  group('operations', () {
    test('health check reports database and ingestion state', () async {
      final c = _container();
      final r = await _run(healthz.onRequest, _ctx(c, _req('GET', '/healthz')));
      expect(r.statusCode, 200);
      final body = await _json(r);
      expect(body['status'], 'ok');
      expect((body['feeds'] as Map)['stale'], isTrue, reason: 'nothing ingested yet');
    });

    test('request log omits query strings', () async {
      final lines = <String>[];
      final handler = requestLoggingMiddleware(sink: lines.add)((_) => Response(statusCode: 204));
      final ctx = _Ctx();
      when(() => ctx.request).thenReturn(_req('GET', '/api/news/search?q=secret&token=abc'));
      await handler(ctx);
      final entry = jsonDecode(lines.single) as Map<String, dynamic>;
      expect(entry['path'], '/api/news/search');
      expect(entry['status'], 204);
      expect(lines.single, isNot(contains('secret')));
    });

    test('search finds stories by title, tag and compact terms', () {
      final repo = NewsRepository(seedDemoContent: false);
      repo.addArticles([_story('s1'), _story('s2')]);
      expect(repo.searchWithTotal('story s1').articles.map((a) => a.id), contains('s1'));
      expect(repo.searchWithTotal('storys2').articles.map((a) => a.id), ['s2']);
      expect(repo.searchWithTotal('nothing-here').total, 0);
    });
  });
}
