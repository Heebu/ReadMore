import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive_helper.dart';
import '../../data/services/deep_link_service.dart';
import '../../data/services/notification_service.dart';
import '../../viewmodels/ads_viewmodel.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';
import '../../viewmodels/notifications_viewmodel.dart';
import '../../viewmodels/reader_viewmodel.dart';
import '../modals/ad_publisher_sheet.dart';
import '../modals/auth_sheet.dart';
import '../modals/edition_sheet.dart';
import '../modals/interests_sheet.dart';
import '../modals/notifications_sheet.dart';
import '../modals/subscription_sheet.dart';
import '../reader/full_coverage_sheet.dart';
import '../screens/archive_screen.dart';
import '../screens/city_chronicle_screen.dart';
import '../screens/curated_screen.dart';
import '../screens/explore_screen.dart';
import '../screens/front_page_screen.dart';
import '../screens/markets_screen.dart';
import '../screens/subscriber_desk_screen.dart';
import '../widgets/masthead_header.dart';
import '../widgets/sticky_audio_bar.dart';

typedef ReaderLauncher = Future<void> Function(
  BuildContext context,
  Article article,
  List<Article> deck,
);

/// Primary adaptive Broadsheet shell with persistent Masthead, section navigation,
/// deep-link routing, notification routing, and docked Morning Audio Briefing bar.
class MainShell extends StatefulWidget {
  final DeepLinkService? deepLinkService;
  final NotificationService? notificationService;
  final ReaderLauncher? customReaderLauncher;

  const MainShell({
    this.deepLinkService,
    this.notificationService,
    this.customReaderLauncher,
    super.key,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const List<String> _sectionLabels = [
    'FRONT PAGE',
    'CURATED',
    'CITY CHRONICLE',
    'FINANCE & TRADE',
    'DESK',
    'TOPICS & SEARCH',
    'THE ARCHIVE',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _wireDeepLinksAndNotifications();
      context.read<AdsViewModel>().syncAds();
      context.read<NotificationsViewModel>().syncNotifications();
    });
  }

  void _wireDeepLinksAndNotifications() {
    final deepLinks = widget.deepLinkService;
    if (deepLinks != null) {
      deepLinks.init(_handleDeepLinkTarget);
    }
    final notifs = widget.notificationService;
    if (notifs != null) {
      notifs.init(
        onNotificationTap: (payload) {
          final target = DeepLinkTarget.parse(Uri.parse(payload));
          _handleDeepLinkTarget(target);
        },
      );
    }
  }

  Future<void> _handleDeepLinkTarget(DeepLinkTarget target) async {
    if (!mounted) return;
    final feed = context.read<NewsFeedViewModel>();
    switch (target.type) {
      case DeepLinkType.article:
        await _openArticleById(target.value);
        break;
      case DeepLinkType.category:
        feed.selectTab(0);
        await feed.setSelectedCategory(target.value);
        break;
      case DeepLinkType.city:
        feed.selectTab(2);
        await feed.setCity(target.value);
        break;
      case DeepLinkType.markets:
        feed.selectTab(3);
        if (target.value.isNotEmpty) {
          await feed.setMarketSector(target.value);
        }
        break;
      case DeepLinkType.search:
        feed.selectTab(5);
        feed.setSearchQuery(target.value, immediate: true);
        break;
      case DeepLinkType.resetPassword:
        if (mounted) {
          await AuthSheet.show(
            context,
            initialTab: 'forgot',
            initialResetCode: target.value,
          );
        }
        break;
      case DeepLinkType.archive:
        feed.selectTab(6);
        break;
      case DeepLinkType.unknown:
        break;
    }
  }

  Future<void> _openArticle(Article article, {List<Article>? deck}) async {
    if (!mounted) return;
    final auth = context.read<AuthViewModel>();
    final feed = context.read<NewsFeedViewModel>();
    final readerVm = context.read<ReaderViewModel>();
    auth.recordHistoryVisit(article.id);
    final resolvedDeck = deck ?? feed.articles;

    if (widget.customReaderLauncher != null) {
      await widget.customReaderLauncher!(context, article, resolvedDeck);
      return;
    }

    await readerVm.openArticle(
      article,
      deck: resolvedDeck,
      audioAutoplay:
          auth.isAuthenticated && auth.currentUser.preferences.audioAutoplay,
    );
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _QuickDispatchReaderSheet(onClose: () {
        readerVm.stopNarration();
        Navigator.of(ctx).pop();
      }),
    );
  }

  Future<void> _openArticleById(String articleId) async {
    final feed = context.read<NewsFeedViewModel>();
    final readerVm = context.read<ReaderViewModel>();
    final match =
        await readerVm.openArticleById(articleId, deck: feed.articles);
    if (match != null && mounted) {
      await _openArticle(match, deck: feed.articles);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final feed = context.watch<NewsFeedViewModel>();
    final isTablet = ResponsiveHelper.isTablet(context);
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    final body = switch (feed.activeTabIndex) {
      0 => FrontPageScreen(
          onOpenArticle: _openArticle,
          onOpenFullCoverage: () => FullCoverageSheet.show(
            context,
            onOpenArticle: (a) => _openArticle(a, deck: feed.articles),
          ),
          onSearchTag: (tag) {
            feed.searchByHashtag(tag);
            feed.selectTab(5);
          },
          onOpenCityTab: () => feed.selectTab(2),
        ),
      1 => CuratedScreen(
          onOpenArticle: _openArticle,
          onTuneInterests: () => InterestsSheet.show(context),
        ),
      2 => CityChronicleScreen(onOpenArticle: _openArticle),
      3 => MarketsScreen(onOpenArticle: _openArticle),
      4 => SubscriberDeskScreen(
          onOpenAuth: () => AuthSheet.show(context),
          onOpenSubscription: () => SubscriptionSheet.show(context),
          onOpenAdPublisher: () => AdPublisherSheet.show(context),
          onOpenInterests: () => InterestsSheet.show(context),
          onOpenNotifications: () => NotificationsSheet.show(
            context,
            onOpenArticleId: _openArticleById,
          ),
        ),
      5 => ExploreScreen(onOpenArticle: _openArticle),
      _ => ArchiveScreen(
          onOpenArticle: _openArticle,
          onOpenSignIn: () => AuthSheet.show(context),
        ),
    };

    return Scaffold(
      backgroundColor: AppColors.paperBg(isDark),
      body: SafeArea(
        child: Column(
          children: [
            MastheadHeader(
              onOpenNotifications: () => NotificationsSheet.show(
                context,
                onOpenArticleId: _openArticleById,
              ),
              onOpenEdition: () => EditionSheet.show(context),
              onOpenAuth: () => AuthSheet.show(context),
              onOpenSearch: () => feed.selectTab(5),
              onOpenSubscription: () => SubscriptionSheet.show(context),
            ),

            // Broadsheet Section Directory Ribbon
            Container(
              color: AppColors.navBg(isDark),
              padding: EdgeInsets.symmetric(vertical: 6.h),
              child: SizedBox(
                height: 30.h.clamp(28, 36),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: 14.w),
                  itemCount: _sectionLabels.length,
                  separatorBuilder: (_, _) => SizedBox(width: 6.w),
                  itemBuilder: (context, index) {
                    final selected = feed.activeTabIndex == index;
                    return InkWell(
                      onTap: () => feed.selectTab(index),
                      child: Container(
                        alignment: Alignment.center,
                        padding: EdgeInsets.symmetric(
                            horizontal: 10.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: selected ? ink : Colors.transparent,
                          border: Border.all(
                            color: selected ? ink : AppColors.rule(isDark),
                          ),
                          borderRadius: BorderRadius.circular(2.r),
                        ),
                        child: Text(
                          _sectionLabels[index],
                          style: AppTypography.deskLabel(
                            fontSize: 9.5.sp.clamp(9, 11.5),
                            color: selected
                                ? (isDark
                                    ? AppColors.inkBlack
                                    : AppColors.paperWhite)
                                : ink,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Divider(color: AppColors.rule(isDark)),

            Expanded(
              child: isTablet
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: feed.activeTabIndex,
                          backgroundColor: AppColors.surfaceBg(isDark),
                          indicatorColor: AppColors.ribbonBg(isDark),
                          selectedIconTheme: IconThemeData(color: ink),
                          unselectedIconTheme: IconThemeData(color: subInk),
                          labelType: NavigationRailLabelType.all,
                          onDestinationSelected: feed.selectTab,
                          destinations: const [
                            NavigationRailDestination(
                              icon: Icon(Icons.newspaper_outlined),
                              label: Text('Front'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.auto_awesome_outlined),
                              label: Text('Curated'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.location_city_outlined),
                              label: Text('Local'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.show_chart),
                              label: Text('Markets'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.person_outline),
                              label: Text('Desk'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.search),
                              label: Text('Search'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.bookmarks_outlined),
                              label: Text('Archive'),
                            ),
                          ],
                        ),
                        VerticalDivider(
                            width: 1, color: AppColors.rule(isDark)),
                        Expanded(
                          child: Stack(
                            children: [
                              body,
                              const Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: StickyAudioBar(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Stack(
                      children: [
                        body,
                        const Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: StickyAudioBar(),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: isTablet
          ? null
          : NavigationBar(
              backgroundColor: AppColors.surfaceBg(isDark),
              indicatorColor: AppColors.ribbonBg(isDark),
              selectedIndex: feed.activeTabIndex.clamp(0, 4),
              onDestinationSelected: feed.selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.newspaper_outlined),
                  label: 'Front',
                ),
                NavigationDestination(
                  icon: Icon(Icons.auto_awesome_outlined),
                  label: 'Curated',
                ),
                NavigationDestination(
                  icon: Icon(Icons.location_city_outlined),
                  label: 'Local',
                ),
                NavigationDestination(
                  icon: Icon(Icons.show_chart),
                  label: 'Markets',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  label: 'Desk',
                ),
              ],
            ),
    );
  }
}

class _QuickDispatchReaderSheet extends StatelessWidget {
  final VoidCallback onClose;

  const _QuickDispatchReaderSheet({required this.onClose});

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final reader = context.watch<ReaderViewModel>();
    final article = reader.activeArticle;
    if (article == null) return const SizedBox.shrink();
    final ink = AppColors.ink(isDark);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: BoxDecoration(
        color: AppColors.paper(isDark),
        border: Border(top: BorderSide(color: ink, width: 2)),
      ),
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${reader.currentIndex + 1} OF ${reader.deck.length}',
                style: AppTypography.deskLabel(fontSize: 11, color: ink),
              ),
              IconButton(
                onPressed: onClose,
                icon: Icon(Icons.close, color: ink),
              ),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    article.title,
                    style: AppTypography.displayHeadline(
                      fontSize: 22,
                      color: ink,
                    ),
                  ),
                  SizedBox(height: 10.h),
                  Text(
                    article.content ?? article.summary,
                    style: AppTypography.editorialBody(
                      fontSize: reader.fontSize,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
