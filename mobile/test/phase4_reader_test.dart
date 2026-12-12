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
import 'package:mobile/views/reader/newspaper_flip_reader.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<({DeepLinkService deepLinks, NotificationService notifs})> _pumpApp(
  WidgetTester tester,
  Size size,
) async {
  SharedPreferences.setMockInitialValues({});
  GoogleFonts.config.allowRuntimeFetching = false;
  final storage = await TokenStorageService.create();
  final repo = ApiNewsRepository(storage: storage, useSampleData: true);
  final deepLinks = DeepLinkService();
  final notifs = NotificationService();

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ReadMoreMobileApp(
      repository: repo,
      storage: storage,
      deepLinkService: deepLinks,
      notificationService: notifs,
      adMobService: AdMobService(),
      audioService: AudioBriefingService(),
      autoSyncOnStart: false,
    ),
  );
  await tester.pumpAndSettle();
  return (deepLinks: deepLinks, notifs: notifs);
}

void main() {
  testWidgets('Phase 4 — Phone (390x844) opens 3D Newspaper Flip Reader and turns sheets via drag & buttons',
      (tester) async {
    await _pumpApp(tester, const Size(390, 844));

    final openPage = find.text('OPEN PAGE →').first;
    await tester.ensureVisible(openPage);
    await tester.pumpAndSettle();
    await tester.tap(openPage);
    await tester.pumpAndSettle();

    expect(find.byType(NewspaperFlipReader), findsOneWidget);
    expect(find.textContaining('NEWSPAPER SHEET 1 OF'), findsOneWidget);
    expect(find.text('Sign in to join the discussion'), findsWidgets);

    // Interactive horizontal drag turns sheet forward from Page 1 -> Page 2
    await tester.drag(find.byType(NewspaperFlipReader), const Offset(-280, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('NEWSPAPER SHEET 2 OF'), findsOneWidget);

    // PREV SHEET turns back cleanly to Page 1
    await tester.tap(find.text('PREV SHEET'));
    await tester.pumpAndSettle();
    expect(find.textContaining('NEWSPAPER SHEET 1 OF'), findsOneWidget);

    // Close reader cleanly without ancestor lookup errors
    await tester.tap(find.byTooltip('Close broadsheet'));
    await tester.pumpAndSettle();
    expect(find.byType(NewspaperFlipReader), findsNothing);
  });

  testWidgets('Phase 4 — Tablet (1024x768) renders Open Two-Page Book Spread and flips by spread',
      (tester) async {
    await _pumpApp(tester, const Size(1024, 768));

    final openPage = find.text('OPEN PAGE →').first;
    await tester.ensureVisible(openPage);
    await tester.pumpAndSettle();
    await tester.tap(openPage);
    await tester.pumpAndSettle();

    expect(find.byType(NewspaperFlipReader), findsOneWidget);
    expect(find.textContaining('OPEN BOOK EDITION • PAGES 1–2 OF'), findsOneWidget);
    expect(find.textContaining('SHEET 1 OF'), findsOneWidget);
    expect(find.textContaining('SHEET 2 OF'), findsOneWidget);

    // Turn book spread forward -> Pages 3–4
    await tester.tap(find.text('NEXT SHEET'));
    await tester.pumpAndSettle();
    expect(find.textContaining('OPEN BOOK EDITION • PAGES 3–4 OF'), findsOneWidget);
    expect(find.textContaining('SHEET 3 OF'), findsOneWidget);
    expect(find.textContaining('SHEET 4 OF'), findsOneWidget);
  });

  testWidgets('Phase 4 — Deep Link & Notification Tap route straight to target article in Flip Reader',
      (tester) async {
    final services = await _pumpApp(tester, const Size(390, 844));

    services.deepLinks.dispatchString('readmore://article/art-tech-2');
    await tester.pumpAndSettle();

    expect(find.byType(NewspaperFlipReader), findsOneWidget);
    expect(
      find.text('Commercial Fault-Tolerant Quantum Processor Achieves Real-Time Error Correction'),
      findsOneWidget,
    );

    // Close and simulate local notification tap to seed-science-1
    await tester.tap(find.byTooltip('Close broadsheet'));
    await tester.pumpAndSettle();

    services.notifs.simulateNotificationTap('seed-science-1');
    await tester.pumpAndSettle();

    expect(find.byType(NewspaperFlipReader), findsOneWidget);
    expect(
      find.text('Deep Space Observatory Confirms Atmospheric Water Vapor on Nearby Super-Earth'),
      findsOneWidget,
    );
  });
}
