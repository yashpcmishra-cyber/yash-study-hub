import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native Android procedural ambient sound mixer (0 extra packages, 0 MP3 downloads).
/// Uses MainActivity.kt channel `com.yashstudyhub.app/mixer` (AudioTrack synthesis).
class SoundMixerService extends ChangeNotifier {
  SoundMixerService._();
  static final SoundMixerService instance = SoundMixerService._();

  static const MethodChannel _ch = MethodChannel('com.yashstudyhub.app/mixer');

  bool _playing = false;
  int _rain = 45;
  int _brown = 25;
  int _hum = 20;
  int _sleepMin = 0;
  Timer? _sleepTimer;

  bool get playing => _playing;
  int get rain => _rain;
  int get brown => _brown;
  int get hum => _hum;
  int get sleepMin => _sleepMin;

  Future<bool> start() async {
    try {
      final ok = await _ch.invokeMethod<bool>('start', {
        'rain': _rain / 100.0,
        'brown': _brown / 100.0,
        'hum': _hum / 100.0,
      });
      _playing = ok ?? true;
      notifyListeners();
      return _playing;
    } catch (_) {
      _playing = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> stop() async {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepMin = 0;
    _playing = false;
    notifyListeners();
    try {
      await _ch.invokeMethod<void>('stop');
    } catch (_) {}
  }

  Future<void> setVolumes({int? rain, int? brown, int? hum}) async {
    if (rain != null) _rain = rain.clamp(0, 100);
    if (brown != null) _brown = brown.clamp(0, 100);
    if (hum != null) _hum = hum.clamp(0, 100);
    notifyListeners();
    if (_playing) {
      try {
        await _ch.invokeMethod<void>('setVolumes', {
          'rain': _rain / 100.0,
          'brown': _brown / 100.0,
          'hum': _hum / 100.0,
        });
      } catch (_) {}
    }
  }

  void setSleepTimer(int minutes, {VoidCallback? onAutoStop}) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepMin = minutes;
    notifyListeners();
    if (minutes <= 0) return;
    _sleepTimer = Timer(Duration(minutes: minutes), () async {
      await stop();
      onAutoStop?.call();
    });
  }
}
