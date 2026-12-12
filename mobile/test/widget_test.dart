import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile/app.dart';
import 'package:mobile/data/services/admob_service.dart';
import 'package:mobile/data/services/audio_briefing_service.dart';
import 'package:mobile/data/services/deep_link_service.dart';
import 'package:mobile/data/services/news_repository.dart';
import 'package:mobile/data/services/notification_service.dart';
import 'package:mobile/data/services/token_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('ReadMore mobile app smoke test renders broadsheet masthead',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
    final storage = await TokenStorageService.create();
    final repo = ApiNewsRepository(storage: storage, useSampleData: true);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ReadMoreMobileApp(
        repository: repo,
        storage: storage,
        deepLinkService: DeepLinkService(),
        notificationService: NotificationService(),
        adMobService: AdMobService(),
        audioService: AudioBriefingService(),
        autoSyncOnStart: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ReadMore'), findsOneWidget);
    expect(find.text('SIGN IN'), findsOneWidget);
  });
}
