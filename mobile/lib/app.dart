import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/responsive_helper.dart';
import 'data/services/admob_service.dart';
import 'data/services/audio_briefing_service.dart';
import 'data/services/deep_link_service.dart';
import 'data/services/news_repository.dart';
import 'data/services/notification_service.dart';
import 'data/services/token_storage_service.dart';
import 'viewmodels/ads_viewmodel.dart';
import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/news_feed_viewmodel.dart';
import 'viewmodels/notifications_viewmodel.dart';
import 'viewmodels/reader_viewmodel.dart';
import 'views/shell/main_shell.dart';

/// Root ReadMore Mobile Application configuring ScreenUtil and MultiProvider MVVM.
class ReadMoreMobileApp extends StatelessWidget {
  final NewsRepository repository;
  final TokenStorageService storage;
  final DeepLinkService deepLinkService;
  final NotificationService notificationService;
  final AdMobService adMobService;
  final AudioBriefingService audioService;
  final ReaderLauncher? customReaderLauncher;
  final bool autoSyncOnStart;

  const ReadMoreMobileApp({
    required this.repository,
    required this.storage,
    required this.deepLinkService,
    required this.notificationService,
    required this.adMobService,
    required this.audioService,
    this.customReaderLauncher,
    this.autoSyncOnStart = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(
            repository: repository,
            storage: storage,
            autoBootstrap: autoSyncOnStart,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => NewsFeedViewModel(
            repository: repository,
            storage: storage,
            audioService: audioService,
            autoLoad: autoSyncOnStart,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ReaderViewModel(
            repository: repository,
            audioService: audioService,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => NotificationsViewModel(
            repository: repository,
            notificationService: notificationService,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => AdsViewModel(
            repository: repository,
            adMobService: adMobService,
          ),
        ),
      ],
      child: Builder(
        builder: (context) {
          final isDark = context.watch<AuthViewModel>().isDarkMode;
          return ScreenUtilInit(
            designSize: ResponsiveHelper.designSizeFor(context),
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (context, _) {
              return MaterialApp(
                title: 'ReadMore',
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
                home: MainShell(
                  deepLinkService: deepLinkService,
                  notificationService: notificationService,
                  customReaderLauncher: customReaderLauncher,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
