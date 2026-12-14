import 'package:news_models/news_models.dart';
import 'package:read_more_web/core/widgets/assistant/assistant_brain.dart';
import 'package:read_more_web/data/mock_data.dart';
import 'package:test/test.dart';

/// Records what the assistant asked the app to do.
class FakeActions implements AssistantActions {
  final calls = <String>[];
  bool dark = false;

  @override
  List<Article> get topStories => WebMockData.sampleArticles;
  @override
  List<Article> breakingStories = const [];
  @override
  bool get isDarkMode => dark;
  @override
  bool get isSignedIn => false;
  @override
  String get city => 'Lagos';
  @override
  WeatherSnapshot? get weather => null;
  @override
  List<MarketTickerItem> get quotes => const [
        MarketTickerItem(symbol: 'BTC/USD', name: 'Bitcoin', price: 47000, changePercent: -2.1, isPositive: false),
      ];

  @override
  void goTo(String screen) => calls.add('goTo:$screen');
  @override
  void search(String query) => calls.add('search:$query');
  @override
  void setCity(String city) => calls.add('city:$city');
  @override
  void setDarkMode(bool d) {
    dark = d;
    calls.add('dark:$d');
  }

  @override
  void openStory(Article article) => calls.add('open:${article.id}');
  @override
  void openTopics() => calls.add('topics');
  @override
  void openNotifications() => calls.add('notifications');
  @override
  void openSignIn() => calls.add('signin');
  @override
  void openPro() => calls.add('pro');
  @override
  void openEditions() => calls.add('editions');
  @override
  void toggleBriefing() => calls.add('briefing');
}

void main() {
  const brain = AssistantBrain();

  test('opens the top story', () {
    final app = FakeActions();
    final r = brain.reply('Read the top story', app);
    expect(app.calls, ['open:${WebMockData.sampleArticles.first.id}']);
    expect(r.text, contains(WebMockData.sampleArticles.first.title));
  });

  test('search keeps the reader\'s casing and goes to results', () {
    final app = FakeActions();
    brain.reply('search Climate Accord', app);
    expect(app.calls, ['search:Climate Accord']);
  });

  test('navigates to sections', () {
    final app = FakeActions();
    brain.reply('show me the markets', app);
    brain.reply('open my saved stories', app);
    expect(app.calls, ['goTo:markets', 'goTo:library']);
  });

  test('local news for a named city sets the city first', () {
    final app = FakeActions();
    brain.reply('local news in port harcourt', app);
    expect(app.calls, ['city:Port Harcourt', 'goTo:local']);
  });

  test('theme commands', () {
    final app = FakeActions();
    brain.reply('dark mode please', app);
    expect(app.dark, isTrue);
    brain.reply('switch theme', app);
    expect(app.dark, isFalse);
  });

  test('answers a price question from delayed quotes', () {
    final r = brain.reply("what's bitcoin doing?", FakeActions());
    expect(r.text, contains('BTC/USD'));
    expect(r.text, contains('down 2.10%'));
  });

  test('weather unavailable is said plainly, not invented', () {
    final r = brain.reply('weather', FakeActions());
    expect(r.text, contains('unavailable'));
    expect(r.mood, AssistantMood.confused);
  });

  test('unknown requests are declined honestly', () {
    final app = FakeActions();
    final r = brain.reply('book me a flight to Abuja', app);
    expect(app.calls, isEmpty);
    expect(r.mood, AssistantMood.confused);
  });
}
