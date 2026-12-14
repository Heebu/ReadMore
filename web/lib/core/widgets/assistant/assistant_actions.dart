import 'package:news_models/news_models.dart';
import '../../../viewmodels/news_app_viewmodel.dart';
import 'assistant_brain.dart';

/// Connects [AssistantBrain] to the app's view model.
class VmAssistantActions implements AssistantActions {
  VmAssistantActions(this.vm);
  final NewsAppViewModel vm;

  @override
  List<Article> get topStories => vm.headlinesArticles;
  @override
  List<Article> get breakingStories => vm.breakingArticles;
  @override
  bool get isDarkMode => vm.isDarkMode;
  @override
  bool get isSignedIn => vm.isAuthenticated;
  @override
  String get city => vm.selectedCity;
  @override
  WeatherSnapshot? get weather => vm.currentWeather;
  @override
  List<MarketTickerItem> get quotes => vm.allMarketTickers;

  @override
  void goTo(String screen) => vm.setActiveScreen(screen);
  @override
  void search(String query) => vm.setSearchQuery(query);
  @override
  void setCity(String city) => vm.setCity(city);
  @override
  void setDarkMode(bool dark) {
    if (vm.isDarkMode != dark) vm.toggleDarkMode();
  }

  @override
  void openStory(Article article) => vm.openArticleReader(article);
  @override
  void openTopics() => vm.openInterestsModal();
  @override
  void openNotifications() => vm.toggleNotificationsModal();
  @override
  void openSignIn() => vm.openAuthModal();
  @override
  void openPro() => vm.openSubscriptionModal();
  @override
  void openEditions() => vm.openEditionModal();
  @override
  void toggleBriefing() => vm.toggleBottomBriefing();
}
