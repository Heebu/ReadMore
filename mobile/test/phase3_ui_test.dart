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

Future<void> _pumpAppAtSize(WidgetTester tester, Size size) async {
  SharedPreferences.setMockInitialValues({});
  GoogleFonts.config.allowRuntimeFetching = false;
  final storage = await TokenStorageService.create();
  final repository = ApiNewsRepository(storage: storage, useSampleData: true);

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ReadMoreMobileApp(
      repository: repository,
      storage: storage,
      deepLinkService: DeepLinkService(),
      notificationService: NotificationService(),
      adMobService: AdMobService(),
      audioService: AudioBriefingService(),
      autoSyncOnStart: false,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Phase 3 — Phone layout (390x844) renders Masthead, Hero, Full Coverage & Nav cleanly',
      (tester) async {
    await _pumpAppAtSize(tester, const Size(390, 844));

    expect(find.text('ReadMore'), findsOneWidget);
    expect(find.text('SIGN IN'), findsOneWidget);
    expect(find.text('✦ SPECIAL DISPATCH'), findsOneWidget);
    expect(find.text('❖ FULL COVERAGE DOSSIER'), findsOneWidget);

    // Navigate to Desk tab and verify Guest isolation
    await tester.tap(find.text('Desk'));
    await tester.pumpAndSettle();
    expect(find.text('✦ GUEST READER DESK'), findsOneWidget);
  });

  testWidgets('Phase 3 — Tablet layout (1024x768) renders NavigationRail and broadsheet sidebar',
      (tester) async {
    await _pumpAppAtSize(tester, const Size(1024, 768));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.textContaining('WEATHER BUREAU'), findsOneWidget);
    expect(find.text('TRENDING FOLIO TAGS'), findsOneWidget);
  });
}
