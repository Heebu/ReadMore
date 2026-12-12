import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/data/mock/mock_data.dart';
import 'package:mobile/data/services/deep_link_service.dart';
import 'package:mobile/data/services/news_repository.dart';
import 'package:mobile/data/services/token_storage_service.dart';
import 'package:mobile/viewmodels/ads_viewmodel.dart';
import 'package:mobile/viewmodels/auth_viewmodel.dart';
import 'package:mobile/viewmodels/news_feed_viewmodel.dart';
import 'package:mobile/viewmodels/notifications_viewmodel.dart';
import 'package:mobile/viewmodels/reader_viewmodel.dart';
import 'package:news_models/news_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

ApiNewsRepository _buildMockRepo(TokenStorageService storage) {
  final client = MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/api/auth/login')) {
      return http.Response(
        jsonEncode({
          'token': 'jwt_phase2',
          'user': {
            'id': 'u-2',
            'email': 'demo@readmore.com',
            'displayName': 'News Reader',
            'role': 'user',
            'createdAt': '2026-11-27T10:00:00.000Z',
            'subscriptionTier': 'free',
            'adFreeEnabled': false,
            'readingStreakDays': 2,
            'articlesReadCount': 8,
            'preferences': {
              'followedTopics': ['Clean Energy', 'AI'],
              'locationCity': 'New York',
              'locationCountry': 'United States',
              'audioAutoplay': false,
              'darkMode': false,
            },
          },
        }),
        200,
      );
    }
    if (path.endsWith('/api/user/subscription') && request.method == 'POST') {
      return http.Response(
        jsonEncode({
          'user': {
            'id': 'u-2',
            'email': 'demo@readmore.com',
            'displayName': 'News Reader',
            'role': 'user',
            'createdAt': '2026-11-27T10:00:00.000Z',
            'subscriptionTier': 'pro',
            'adFreeEnabled': true,
            'readingStreakDays': 2,
            'articlesReadCount': 8,
            'preferences': {
              'followedTopics': ['Clean Energy', 'AI'],
              'locationCity': 'New York',
              'locationCountry': 'United States',
            },
          },
        }),
        200,
      );
    }
    if (path.contains('/comments') && request.method == 'GET') {
      return http.Response(
        jsonEncode({
          'articleId': 'seed-top-1',
          'count': 1,
          'comments': [MobileMockData.initialComments.first.toJson()],
        }),
        200,
      );
    }
    if (path.contains('/comments') && request.method == 'POST') {
      final decoded = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'comment': ArticleComment(
            id: 'cmt_server_1',
            articleId: 'seed-top-1',
            author: decoded['author'] as String,
            avatarUrl: decoded['avatarUrl'] as String,
            text: decoded['text'] as String,
            timeAgo: 'Just now',
          ).toJson(),
        }),
        201,
      );
    }
    if (path.endsWith('/api/news')) {
      return http.Response(
        jsonEncode({
          'total': MobileMockData.sampleArticles.length,
          'hasMore': false,
          'articles':
              MobileMockData.sampleArticles.map((a) => a.toJson()).toList(),
        }),
        200,
      );
    }
    return http.Response('{}', 200);
  });

  return ApiNewsRepository(
    baseUrl: 'http://localhost:8085/api',
    client: client,
    storage: storage,
    useSampleData: true,
  );
}

void main() {
  group('Phase 2 — DeepLinkService, ViewModels & Ads/Notifications', () {
    test('DeepLinkTarget parses custom scheme and HTTPS readmore.news URIs', () {
      final articleTarget =
          DeepLinkTarget.parse(Uri.parse('readmore://article/seed-top-1'));
      expect(articleTarget.type, DeepLinkType.article);
      expect(articleTarget.value, 'seed-top-1');

      final httpsArticle = DeepLinkTarget.parse(
        Uri.parse('https://readmore.news/article/art-tech-2'),
      );
      expect(httpsArticle.type, DeepLinkType.article);
      expect(httpsArticle.value, 'art-tech-2');

      final cityTarget =
          DeepLinkTarget.parse(Uri.parse('readmore://city/London'));
      expect(cityTarget.type, DeepLinkType.city);
      expect(cityTarget.value, 'London');

      final searchTarget =
          DeepLinkTarget.parse(Uri.parse('readmore://search?q=climate'));
      expect(searchTarget.type, DeepLinkType.search);
      expect(searchTarget.value, 'climate');

      final resetTarget = DeepLinkTarget.parse(
        Uri.parse('readmore://reset-password?code=654321'),
      );
      expect(resetTarget.type, DeepLinkType.resetPassword);
      expect(resetTarget.value, '654321');
    });

    test('AuthViewModel manages Guest -> Sign In -> Pro -> Sign Out cleanly',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await TokenStorageService.create();
      final repo = _buildMockRepo(storage);
      final authVm = AuthViewModel(
        repository: repo,
        storage: storage,
        autoBootstrap: false,
      );

      expect(authVm.isAuthenticated, isFalse);
      expect(authVm.commentAuthorLabel, 'Guest Reader');
      expect(authVm.isAdFree, isFalse);

      final ok = await authVm.signInWithEmail('demo@readmore.com', 'Password123!');
      expect(ok, isTrue);
      expect(authVm.isAuthenticated, isTrue);
      expect(authVm.commentAuthorLabel, 'News Reader');

      await authVm.upgradeToPro();
      expect(authVm.isPro, isTrue);
      expect(authVm.isAdFree, isTrue);

      await authVm.signOut();
      expect(authVm.isAuthenticated, isFalse);
      expect(authVm.currentUser.displayName, 'Guest Reader');
      expect(authVm.isAdFree, isFalse);
    });

    test('NewsFeedViewModel syncs city to edition and clears search on Front Page',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await TokenStorageService.create();
      final repo = _buildMockRepo(storage);
      final feedVm = NewsFeedViewModel(
        repository: repo,
        storage: storage,
        autoLoad: false,
      );

      await feedVm.setCity('London');
      expect(feedVm.selectedCity, 'London');
      expect(feedVm.selectedEdition, 'United Kingdom');

      await feedVm.setCity('Lagos');
      expect(feedVm.selectedEdition, 'Nigeria');

      feedVm.setSearchQuery('climate', immediate: true);
      expect(feedVm.searchQuery, 'climate');
      feedVm.selectTab(0);
      expect(feedVm.searchQuery, isEmpty);
      feedVm.dispose();
    });

    test('ReaderViewModel navigates page-flip and open-book spread decks + dedupes comments',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await TokenStorageService.create();
      final repo = _buildMockRepo(storage);
      final readerVm = ReaderViewModel(repository: repo);

      await readerVm.openArticle(MobileMockData.sampleArticles.first);
      expect(readerVm.currentIndex, 0);
      expect(readerVm.companionArticle, isNotNull);

      await readerVm.nextPage(spreadStep: true);
      expect(readerVm.currentIndex, 2);

      await readerVm.prevPage(spreadStep: true);
      expect(readerVm.currentIndex, 0);

      await readerVm.postComment('Important broadsheet dispatch!', author: 'News Reader');
      expect(
        readerVm.comments.where((c) => c.text == 'Important broadsheet dispatch!').length,
        1,
      );

      await readerVm.toggleLikeActiveArticle();
      expect(readerVm.isArticleLiked('seed-top-1'), isTrue);
    });

    test('NotificationsViewModel & AdsViewModel track read state and campaign clicks',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await TokenStorageService.create();
      final repo = _buildMockRepo(storage);
      final notifVm = NotificationsViewModel(repository: repo);
      final adsVm = AdsViewModel(repository: repo);

      expect(notifVm.unreadCount, greaterThan(0));
      await notifVm.markAllAsRead();
      expect(notifVm.hasUnread, isFalse);

      final nativeAd = adsVm.pickAd(
        placement: AdPlacement.inFeedNative,
        category: 'tech',
      );
      expect(nativeAd, isNotNull);
      final beforeClicks = nativeAd!.clicks;
      await adsVm.recordAdClick(nativeAd.id);
      expect(
        adsVm.ads.firstWhere((a) => a.id == nativeAd.id).clicks,
        beforeClicks + 1,
      );
    });
  });
}
