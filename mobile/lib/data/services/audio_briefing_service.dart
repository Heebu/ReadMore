import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Safe wrapper over [FlutterTts] for spoken dispatch narration and Morning Briefing.
class AudioBriefingService {
  FlutterTts? _tts;
  bool _isConfigured = false;

  AudioBriefingService([FlutterTts? tts]) : _tts = tts;

  FlutterTts? _ensureTts() {
    if (kIsWeb) return _tts;
    try {
      return _tts ??= FlutterTts();
    } catch (_) {
      return null;
    }
  }

  Future<void> speak(String text, {double rate = 1.0}) async {
    final tts = _ensureTts();
    if (tts == null || text.trim().isEmpty) return;
    try {
      if (!_isConfigured) {
        await tts.setLanguage('en-US');
        _isConfigured = true;
      }
      await tts.setSpeechRate((rate * 0.5).clamp(0.25, 1.0));
      await tts.speak(text);
    } catch (_) {}
  }

  Future<void> stop() async {
    final tts = _tts;
    if (tts == null) return;
    try {
      await tts.stop();
    } catch (_) {}
  }
}
