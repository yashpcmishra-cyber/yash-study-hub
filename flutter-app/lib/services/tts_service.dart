import 'package:flutter/services.dart';

/// Lightweight native Android TextToSpeech bridge (0 extra pub packages, 0 Firestore calls).
/// Uses MainActivity.kt channel `com.yashstudyhub.app/tts`.
class TtsService {
  TtsService._();

  static const MethodChannel _ch = MethodChannel('com.yashstudyhub.app/tts');

  static Future<bool> speak(String text, {double rate = 0.95}) async {
    final clean = text.trim();
    if (clean.isEmpty) return false;
    try {
      final ok = await _ch.invokeMethod<bool>('speak', {
        'text': clean,
        'rate': rate,
      });
      return ok ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _ch.invokeMethod<void>('stop');
    } catch (_) {}
  }
}
