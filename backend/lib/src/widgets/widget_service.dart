import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:news_models/news_models.dart';

/// Live weather with when it was fetched.
class WeatherResult {
  WeatherResult(this.weather, this.asOf);
  final WeatherSnapshot weather;
  final DateTime asOf;
}

/// Market quotes, the providers they came from, and the age of the oldest.
class MarketsResult {
  MarketsResult(this.markets, this.asOf, this.sources);
  final List<MarketTickerItem> markets;
  final DateTime? asOf;
  final List<String> sources;
}

class _Cached<T> {
  _Cached(this.value, this.fetchedAt);
  final T value;
  final DateTime fetchedAt;
}

/// Real weather (Open-Meteo) and market data (CoinGecko, Frankfurter/ECB and,
/// with an API key, Finnhub). Nothing is invented: when a provider fails and
/// no recent copy is cached, that data is simply missing.
class WidgetService {
  WidgetService({
    http.Client? httpClient,
    this.finnhubApiKey,
    this.weatherTtl = const Duration(minutes: 15),
    this.marketsTtl = const Duration(minutes: 5),
    this.maxStale = const Duration(hours: 1),
    DateTime Function()? clock,
  })  : _http = httpClient ?? http.Client(),
        _now = clock ?? DateTime.now;

  final http.Client _http;
  final String? finnhubApiKey;
  final Duration weatherTtl;
  final Duration marketsTtl;

  /// How old a cached value may be when the provider is failing.
  final Duration maxStale;
  final DateTime Function() _now;

  static const weatherSource = 'Open-Meteo';
  static const weatherAttributionUrl = 'https://open-meteo.com/';
  static const _timeout = Duration(seconds: 8);
  static const _userAgent = 'ReadMoreBot/1.0 (+https://readmore.news/about/bot)';

  final Map<String, _Cached<({double lat, double lng, String name, String country})?>> _geo = {};
  final Map<String, _Cached<WeatherResult>> _weather = {};
  final Map<String, _Cached<List<MarketTickerItem>>> _markets = {};
  final Map<String, Future<void>> _inflight = {};

  // ---------------------------------------------------------------- weather

  /// Weather for [city], or for [lat]/[lng] when given. Null when unavailable.
  Future<WeatherResult?> getWeather({String? city, double? lat, double? lng}) async {
    final name = (city == null || city.trim().isEmpty) ? null : city.trim();
    if (name != null && name.length > 80) return null;

    ({double lat, double lng, String name, String country})? place;
    if (lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180) {
      place = (lat: _round(lat), lng: _round(lng), name: name ?? 'Your location', country: '');
    } else {
      place = await _geocode(name ?? 'New York');
    }
    if (place == null) return null;

    final key = '${place.lat},${place.lng}';
    final cached = _weather[key];
    if (cached != null && _now().difference(cached.fetchedAt) < weatherTtl) return cached.value;

    try {
      final result = await _fetchWeather(place);
      _weather[key] = _Cached(result, _now());
      return result;
    } catch (e) {
      stderr.writeln('[widgets] weather fetch failed: $e');
      if (cached != null && _now().difference(cached.fetchedAt) < maxStale) return cached.value;
      return null;
    }
  }

  static double _round(double v) => (v * 100).roundToDouble() / 100;

  Future<({double lat, double lng, String name, String country})?> _geocode(String city) async {
    final key = city.toLowerCase();
    final cached = _geo[key];
    if (cached != null && _now().difference(cached.fetchedAt) < const Duration(days: 1)) {
      return cached.value;
    }
    try {
      final json = await _getJson(Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': city,
        'count': '1',
        'language': 'en',
      })) as Map<String, dynamic>;
      final results = json['results'] as List<dynamic>?;
      final first = (results == null || results.isEmpty) ? null : results.first as Map<String, dynamic>;
      final place = first == null
          ? null
          : (
              lat: _round((first['latitude'] as num).toDouble()),
              lng: _round((first['longitude'] as num).toDouble()),
              name: first['name'] as String? ?? city,
              country: first['country_code'] as String? ?? '',
            );
      _geo[key] = _Cached(place, _now());
      return place;
    } catch (e) {
      stderr.writeln('[widgets] geocoding failed: $e');
      return cached?.value;
    }
  }

  Future<WeatherResult> _fetchWeather(({double lat, double lng, String name, String country}) place) async {
    final forecastFuture = _getJson(Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${place.lat}',
      'longitude': '${place.lng}',
      'current': 'temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m,is_day',
      'daily': 'weather_code,temperature_2m_max',
      'forecast_days': '4',
      'timezone': 'auto',
    }));
    // Air quality is a nice-to-have: a failure leaves it at 0 (unknown).
    final aqiFuture = _getJson(Uri.https('air-quality-api.open-meteo.com', '/v1/air-quality', {
      'latitude': '${place.lat}',
      'longitude': '${place.lng}',
      'current': 'us_aqi',
    })).then<Object?>((v) => v).catchError((Object _) => null);

    final forecast = await forecastFuture as Map<String, dynamic>;
    final aqiJson = await aqiFuture as Map<String, dynamic>?;

    final current = forecast['current'] as Map<String, dynamic>;
    final code = (current['weather_code'] as num).toInt();
    final isDay = (current['is_day'] as num?)?.toInt() != 0;

    final daily = forecast['daily'] as Map<String, dynamic>?;
    final days = <DailyWeatherForecast>[];
    if (daily != null) {
      final dates = (daily['time'] as List<dynamic>).cast<String>();
      final codes = daily['weather_code'] as List<dynamic>;
      final maxes = daily['temperature_2m_max'] as List<dynamic>;
      for (var i = 1; i < dates.length && days.length < 3; i++) {
        final date = DateTime.tryParse(dates[i]);
        if (date == null || codes[i] == null || maxes[i] == null) continue;
        final c = (codes[i] as num).toInt();
        days.add(DailyWeatherForecast(
          day: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][date.weekday - 1],
          temperatureC: (maxes[i] as num).toDouble(),
          condition: describeWeatherCode(c),
          iconCode: _emoji(c),
        ));
      }
    }

    final aqi = ((aqiJson?['current'] as Map<String, dynamic>?)?['us_aqi'] as num?)?.round() ?? 0;

    return WeatherResult(
      WeatherSnapshot(
        city: place.name,
        country: place.country,
        temperatureC: (current['temperature_2m'] as num).toDouble(),
        condition: describeWeatherCode(code),
        iconCode: _iconCode(code, isDay: isDay),
        humidity: (current['relative_humidity_2m'] as num?)?.round() ?? 0,
        windSpeedKmh: (current['wind_speed_10m'] as num?)?.toDouble() ?? 0,
        stationCode: '',
        airQualityIndex: aqi,
        forecast: days,
      ),
      // Open-Meteo reports local time without an offset; use the fetch time.
      _now().toUtc(),
    );
  }

  /// WMO weather interpretation codes, as used by Open-Meteo.
  static String describeWeatherCode(int code) {
    if (code == 0) return 'Clear';
    if (code == 1) return 'Mainly Clear';
    if (code == 2) return 'Partly Cloudy';
    if (code == 3) return 'Overcast';
    if (code == 45 || code == 48) return 'Fog';
    if (code >= 51 && code <= 57) return 'Drizzle';
    if (code >= 61 && code <= 67) return 'Rain';
    if (code >= 71 && code <= 77) return 'Snow';
    if (code >= 80 && code <= 82) return 'Showers';
    if (code == 85 || code == 86) return 'Snow Showers';
    if (code >= 95) return 'Thunderstorm';
    return 'Unknown';
  }

  static String _iconCode(int code, {required bool isDay}) {
    if (code <= 1) return isDay ? 'sunny' : 'clear-night';
    if (code == 2) return isDay ? 'partly-cloudy-day' : 'partly-cloudy-night';
    if (code == 3) return 'cloudy';
    if (code == 45 || code == 48) return 'fog';
    if ((code >= 71 && code <= 77) || code == 85 || code == 86) return 'snow';
    if (code >= 95) return 'thunderstorm';
    return 'rainy';
  }

  static String _emoji(int code) {
    if (code <= 1) return '☀️';
    if (code == 2) return '⛅';
    if (code == 3) return '☁️';
    if (code == 45 || code == 48) return '🌫️';
    if ((code >= 71 && code <= 77) || code == 85 || code == 86) return '❄️';
    if (code >= 95) return '⛈️';
    return '🌧️';
  }

  // ---------------------------------------------------------------- markets

  static const _crypto = {
    'bitcoin': ('BTC/USD', 'Bitcoin'),
    'ethereum': ('ETH/USD', 'Ethereum'),
    'solana': ('SOL/USD', 'Solana'),
  };

  /// Finnhub's free tier has no index quotes, so indices are shown through the
  /// ETFs that track them, and named as such.
  static const _equities = {
    'SPY': ('S&P 500 ETF (SPY)', 'Indices'),
    'QQQ': ('Nasdaq-100 ETF (QQQ)', 'Indices'),
    'DIA': ('Dow Jones ETF (DIA)', 'Indices'),
    'NVDA': ('NVIDIA Corp', 'Tech'),
    'AAPL': ('Apple Inc', 'Tech'),
    'MSFT': ('Microsoft Corp', 'Tech'),
    'USO': ('US Oil Fund (USO)', 'Energy'),
    'GLD': ('Gold ETF (GLD)', 'Energy'),
  };

  /// Sector names the apps send, mapped to provider groups.
  static String? _normaliseSector(String? sector) {
    final s = sector?.trim().toLowerCase() ?? '';
    if (s.isEmpty || s == 'all') return null;
    if (s == 'tech equities') return 'tech';
    if (s == 'commodities') return 'energy';
    return s;
  }

  Future<MarketsResult> getMarkets({String? sector}) async {
    final groups = <String, Future<List<MarketTickerItem>> Function()>{
      'CoinGecko': _fetchCrypto,
      'Frankfurter': _fetchCurrencies,
      if (finnhubApiKey != null) 'Finnhub': _fetchEquities,
    };

    final items = <MarketTickerItem>[];
    final sources = <String>[];
    DateTime? oldest;
    await Future.wait(groups.entries.map((g) async {
      final got = await _cachedGroup(g.key, g.value);
      if (got == null || got.value.isEmpty) return;
      sources.add(g.key);
      items.addAll(got.value);
      if (oldest == null || got.fetchedAt.isBefore(oldest!)) oldest = got.fetchedAt;
    }));

    const order = ['Indices', 'Tech', 'Energy', 'Crypto', 'Currencies'];
    items.sort((a, b) => order.indexOf(a.sector).compareTo(order.indexOf(b.sector)));
    sources.sort();

    final wanted = _normaliseSector(sector);
    final filtered = wanted == null ? items : items.where((m) => m.sector.toLowerCase() == wanted).toList();
    return MarketsResult(filtered, filtered.isEmpty ? null : oldest?.toUtc(), filtered.isEmpty ? const [] : sources);
  }

  Future<_Cached<List<MarketTickerItem>>?> _cachedGroup(
    String key,
    Future<List<MarketTickerItem>> Function() fetch,
  ) async {
    final cached = _markets[key];
    if (cached != null && _now().difference(cached.fetchedAt) < marketsTtl) return cached;

    // One fetch per provider at a time, however many readers ask.
    final pending = _inflight[key] ??= () async {
      try {
        _markets[key] = _Cached(await fetch(), _now());
      } catch (e) {
        stderr.writeln('[widgets] $key fetch failed: $e');
      }
    }()
        .whenComplete(() {
      // Must not return the removed future: whenComplete would wait on itself.
      _inflight.remove(key);
    });
    await pending;

    final latest = _markets[key];
    if (latest == null || _now().difference(latest.fetchedAt) >= maxStale) return null;
    return latest;
  }

  Future<List<MarketTickerItem>> _fetchCrypto() async {
    final json = await _getJson(Uri.https('api.coingecko.com', '/api/v3/coins/markets', {
      'vs_currency': 'usd',
      'ids': _crypto.keys.join(','),
      'sparkline': 'true',
      'price_change_percentage': '24h',
    })) as List<dynamic>;
    final out = <MarketTickerItem>[];
    for (final row in json.cast<Map<String, dynamic>>()) {
      final meta = _crypto[row['id']];
      final price = row['current_price'] as num?;
      if (meta == null || price == null) continue;
      final change = (row['price_change_percentage_24h'] as num?)?.toDouble() ?? 0;
      final spark = ((row['sparkline_in_7d'] as Map<String, dynamic>?)?['price'] as List<dynamic>?)
              ?.whereType<num>()
              .map((n) => n.toDouble())
              .toList() ??
          const <double>[];
      out.add(MarketTickerItem(
        symbol: meta.$1,
        name: meta.$2,
        price: price.toDouble(),
        changePercent: _r2(change),
        isPositive: change >= 0,
        sector: 'Crypto',
        sparkline: _thin(spark, 24),
      ));
    }
    return out;
  }

  /// ECB reference rates (published once per working day).
  Future<List<MarketTickerItem>> _fetchCurrencies() async {
    final today = _now().toUtc();
    final start = today.subtract(const Duration(days: 14));
    final from = '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    final json = await _getJson(Uri.https('api.frankfurter.dev', '/v1/$from..', {
      'base': 'USD',
      'symbols': 'EUR,GBP,JPY,CAD',
    })) as Map<String, dynamic>;
    final rates = (json['rates'] as Map<String, dynamic>).entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (rates.length < 2) return const [];

    List<double> series(String ccy, {required bool invert}) => [
          for (final day in rates)
            if ((day.value as Map<String, dynamic>)[ccy] is num)
              invert
                  ? 1 / ((day.value as Map<String, dynamic>)[ccy] as num).toDouble()
                  : ((day.value as Map<String, dynamic>)[ccy] as num).toDouble(),
        ];

    MarketTickerItem? pair(String symbol, String name, String ccy, {required bool invert}) {
      final s = series(ccy, invert: invert);
      if (s.length < 2) return null;
      final change = (s.last - s[s.length - 2]) / s[s.length - 2] * 100;
      return MarketTickerItem(
        symbol: symbol,
        name: name,
        price: double.parse(s.last.toStringAsFixed(4)),
        changePercent: _r2(change),
        isPositive: change >= 0,
        sector: 'Currencies',
        sparkline: s.map((v) => double.parse(v.toStringAsFixed(4))).toList(),
      );
    }

    return [
      pair('EUR/USD', 'Euro / US Dollar', 'EUR', invert: true),
      pair('GBP/USD', 'British Pound / US Dollar', 'GBP', invert: true),
      pair('USD/JPY', 'US Dollar / Japanese Yen', 'JPY', invert: false),
      pair('USD/CAD', 'US Dollar / Canadian Dollar', 'CAD', invert: false),
    ].whereType<MarketTickerItem>().toList();
  }

  Future<List<MarketTickerItem>> _fetchEquities() async {
    final results = await Future.wait(_equities.entries.map((e) async {
      try {
        final q = await _getJson(Uri.https('finnhub.io', '/api/v1/quote', {
          'symbol': e.key,
          'token': finnhubApiKey!,
        })) as Map<String, dynamic>;
        final price = (q['c'] as num?)?.toDouble() ?? 0;
        final prev = (q['pc'] as num?)?.toDouble() ?? 0;
        if (price <= 0) return null;
        final change = (q['dp'] as num?)?.toDouble() ?? 0;
        return MarketTickerItem(
          symbol: e.key,
          name: e.value.$1,
          price: price,
          changePercent: _r2(change),
          isPositive: change >= 0,
          sector: e.value.$2,
          sparkline: prev > 0 ? [prev, price] : const [],
        );
      } catch (_) {
        return null;
      }
    }));
    return results.whereType<MarketTickerItem>().toList();
  }

  static double _r2(double v) => (v * 100).roundToDouble() / 100;

  static List<double> _thin(List<double> points, int max) {
    if (points.length <= max) return points;
    final step = points.length / max;
    return [for (var i = 0; i < max; i++) points[(i * step).floor()], points.last];
  }

  Future<Object?> _getJson(Uri uri) async {
    final res = await _http
        .get(uri, headers: {'User-Agent': _userAgent, 'Accept': 'application/json'}).timeout(_timeout);
    if (res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode} from ${uri.host}');
    }
    return jsonDecode(res.body);
  }
}
