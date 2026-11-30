import 'package:flutter/material.dart';
import 'app.dart';
import 'data/services/admob_service.dart';
import 'data/services/audio_briefing_service.dart';
import 'data/services/deep_link_service.dart';
import 'data/services/news_repository.dart';
import 'data/services/notification_service.dart';
import 'data/services/token_storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = await TokenStorageService.create();
  final repository = ApiNewsRepository(storage: storage);
  final deepLinkService = DeepLinkService();
  final notificationService = NotificationService();
  final adMobService = AdMobService();
  final audioService = AudioBriefingService();

  await adMobService.init();

  runApp(
    ReadMoreMobileApp(
      repository: repository,
      storage: storage,
      deepLinkService: deepLinkService,
      notificationService: notificationService,
      adMobService: adMobService,
      audioService: audioService,
    ),
  );
}
