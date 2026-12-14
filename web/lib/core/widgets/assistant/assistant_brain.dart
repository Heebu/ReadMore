import 'package:news_models/news_models.dart';

/// What the assistant can do in the app. `VmAssistantActions` (in
/// assistant_actions.dart) wires it to the view model; tests use a fake.
abstract class AssistantActions {
  List<Article> get topStories;
  List<Article> get breakingStories;
  bool get isDarkMode;
  bool get isSignedIn;
  String get city;
  WeatherSnapshot? get weather;
  List<MarketTickerItem> get quotes;

  void goTo(String screen);
  void search(String query);
  void setCity(String city);
  void setDarkMode(bool dark);
  void openStory(Article article);
  void openTopics();
  void openNotifications();
  void openSignIn();
  void openPro();
  void openEditions();
  void toggleBriefing();
}

class AssistantReply {
  const AssistantReply(this.text, {this.stories = const [], this.mood = AssistantMood.happy});
  final String text;

  /// Stories shown as tappable rows under the reply.
  final List<Article> stories;
  final AssistantMood mood;
}

enum AssistantMood { happy, thinking, confused }

/// Turns what the reader types into an app action and a reply.
///
/// Today this is a keyword router that runs entirely in the browser: honest,
/// instant, and private. It is the single place to plug in a language-model
/// backend later — keep [reply]'s signature and swap the body.
class AssistantBrain {
  const AssistantBrain();

  static const suggestions = [
    "What's breaking?",
    'Read the top story',
    'Show markets',
    'Weather',
    'Search climate',
    'Switch theme',
    'What can you do?',
  ];

  static const _jokes = [
    'Why did the newspaper go to therapy? Too many issues.',
    'I tried to write a joke about paper. It was tearable.',
    'Breaking news: local assistant still not breaking. Yet.',
    'What is black, white and read all over? You, scrolling this page.',
  ];

  AssistantReply reply(String input, AssistantActions app, {int seed = 0}) {
    final raw = input.trim();
    final t = raw.toLowerCase();
    bool has(List<String> words) => words.any(t.contains);

    if (t.isEmpty) return const AssistantReply('Type something, or tap a suggestion below.');

    // Search first: "search X", "find X", "news about X".
    final searchMatch = RegExp(r'^(?:search(?: for)?|find|look up|news (?:about|on))\s+(.+)$').firstMatch(t);
    if (searchMatch != null) {
      final q = raw.substring(raw.length - searchMatch.group(1)!.length).trim();
      app.search(q);
      final hits = app.topStories.where((a) => a.title.toLowerCase().contains(q.toLowerCase())).take(3).toList();
      return AssistantReply(
        hits.isEmpty ? 'Searching for "$q". Results are on the Explore page.' : 'Here is what I found for "$q". All results are on the Explore page.',
        stories: hits,
      );
    }

    if (has(['what can you do', 'help', 'commands'])) {
      return const AssistantReply(
        'I can show breaking news, open the top story, search, switch sections '
        '(markets, local, saved, for you), tell you the weather and prices, '
        'switch light or dark mode, and open topics, notifications or Pro. '
        'Drag me anywhere. Just don\'t shake me.',
      );
    }
    if (has(['who are you', 'your name'])) {
      return const AssistantReply("I'm Scoop, ReadMore's little news helper. Smarter AI answers are on the way.");
    }
    if (RegExp(r'^(hi|hello|hey|yo|good (morning|afternoon|evening))\b').hasMatch(t)) {
      return const AssistantReply('Hello! Want the headlines, or shall I find something for you?');
    }
    if (has(['thank'])) return const AssistantReply('Any time. That is literally my whole job.');
    if (has(['joke', 'funny'])) return AssistantReply(_jokes[seed.abs() % _jokes.length]);

    if (has(['top story', 'lead story', 'main story', 'read the top', 'open the top'])) {
      final top = app.topStories;
      if (top.isEmpty) return const AssistantReply('No stories have loaded yet. Give it a second.', mood: AssistantMood.confused);
      app.openStory(top.first);
      return AssistantReply('Opening "${top.first.title}".');
    }
    if (has(['breaking', "what's new", 'whats new', 'latest', 'headline', 'news today'])) {
      final list = (app.breakingStories.isNotEmpty ? app.breakingStories : app.topStories).take(3).toList();
      app.goTo('headlines');
      if (list.isEmpty) return const AssistantReply('Nothing has loaded yet. Try again in a moment.', mood: AssistantMood.confused);
      return AssistantReply(
        app.breakingStories.isNotEmpty ? 'Breaking right now:' : 'Nothing is breaking. Here are the top stories:',
        stories: list,
      );
    }

    if (has(['weather', 'temperature', 'rain', 'forecast'])) {
      final w = app.weather;
      if (w == null) return AssistantReply('Weather for ${app.city} is unavailable right now.', mood: AssistantMood.confused);
      return AssistantReply('${w.city}: ${w.temperatureC.round()}°C, ${w.condition.toLowerCase()}, humidity ${w.humidity}%.');
    }

    // Price lookups: "bitcoin", "btc price", "eur/usd".
    for (final q in app.quotes) {
      final sym = q.symbol.toLowerCase();
      final base = sym.split('/').first;
      final names = {sym, base, if (base == 'btc') 'bitcoin', if (base == 'eth') 'ethereum', if (base == 'sol') 'solana'};
      if (names.any((n) => n.length > 2 && t.contains(n))) {
        final dir = q.isPositive ? 'up' : 'down';
        return AssistantReply('${q.symbol} is ${q.price.toStringAsFixed(q.price < 10 ? 4 : 2)}, $dir ${q.changePercent.abs().toStringAsFixed(2)}% (delayed quote).');
      }
    }

    if (has(['dark mode', 'night mode', 'dark theme'])) {
      app.setDarkMode(true);
      return const AssistantReply('Lights off. Easy on the eyes.');
    }
    if (has(['light mode', 'day mode', 'light theme'])) {
      app.setDarkMode(false);
      return const AssistantReply('Lights on!');
    }
    if (has(['theme', 'switch mode', 'toggle mode'])) {
      app.setDarkMode(!app.isDarkMode);
      return AssistantReply(app.isDarkMode ? 'Dark mode on.' : 'Light mode on.');
    }

    final localMatch = RegExp(r'local(?: news)?(?: in| for)\s+([a-z .\-]+)$').firstMatch(t);
    if (localMatch != null) {
      final city = localMatch.group(1)!.trim().split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
      app.setCity(city);
      app.goTo('local');
      return AssistantReply('Here is the news from $city.');
    }

    const sections = {
      'markets': ['market', 'stock', 'crypto', 'finance', 'business'],
      'local': ['local', 'near me', 'my city'],
      'library': ['saved', 'bookmark', 'library', 'read later', 'history'],
      'for_you': ['for you', 'recommend', 'personal'],
      'explore': ['explore', 'browse'],
      'profile': ['account', 'profile', 'settings'],
      'headlines': ['home', 'front page', 'top stories'],
    };
    const labels = {
      'markets': 'Markets',
      'local': 'Local',
      'library': 'Saved',
      'for_you': 'For you',
      'explore': 'Explore',
      'profile': 'Account',
      'headlines': 'Top stories',
    };
    if (has(['topic', 'interest'])) {
      app.openTopics();
      return const AssistantReply('Pick the topics you care about.');
    }
    if (has(['notification', 'alert'])) {
      app.openNotifications();
      return const AssistantReply('Here are your notifications.');
    }
    if (has(['sign in', 'log in', 'login', 'register', 'sign up'])) {
      if (app.isSignedIn) return const AssistantReply('You are already signed in.');
      app.openSignIn();
      return const AssistantReply('Opening sign in.');
    }
    if (has(['pro', 'subscribe', 'upgrade', 'ad-free', 'no ads'])) {
      app.openPro();
      return const AssistantReply('Here is ReadMore Pro.');
    }
    if (has(['edition', 'country', 'region'])) {
      app.openEditions();
      return const AssistantReply('Choose your edition.');
    }
    if (has(['briefing', 'podcast', 'listen', 'audio'])) {
      app.toggleBriefing();
      return const AssistantReply('Toggling the morning briefing.');
    }
    for (final e in sections.entries) {
      if (has(e.value)) {
        app.goTo(e.key);
        return AssistantReply('Taking you to ${labels[e.key]}.');
      }
    }

    return const AssistantReply(
      "I can't do that one yet. Smarter AI answers are coming; for now try a suggestion below.",
      mood: AssistantMood.confused,
    );
  }
}
