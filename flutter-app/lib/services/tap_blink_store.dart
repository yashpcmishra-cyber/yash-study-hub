import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TapBlinkColors {
  final Color bg;
  final Color ring;
  final Color glow;
  const TapBlinkColors(this.bg, this.ring, this.glow);
}

/// 0ms Fast-Tap 3D Color-Blink controller (Multi-Color, Gold, Cyan Neon, Off).
/// 100% local SharedPreferences, 0 Firestore reads/writes.
class TapBlinkStore {
  TapBlinkStore._();

  static const String _prefKey = 'ysh_blink_mode';
  static final ValueNotifier<String> mode = ValueNotifier<String>('multi');
  static bool _loaded = false;
  static int _multiIdx = 0;

  static const List<String> _multiKeys = ['gold', 'cyan', 'emerald', 'violet'];

  static void ensureLoaded() {
    if (_loaded) return;
    _loaded = true;
    SharedPreferences.getInstance().then((prefs) {
      final v = prefs.getString(_prefKey);
      if (v == 'multi' || v == 'gold' || v == 'cyan' || v == 'off') {
        mode.value = v!;
      }
    }).catchError((_) {});
  }

  static Future<void> setMode(String m) async {
    final clean = (m == 'gold' || m == 'cyan' || m == 'off') ? m : 'multi';
    _loaded = true;
    mode.value = clean;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, clean);
    } catch (_) {}
  }

  static TapBlinkColors? next({required bool isLight}) {
    ensureLoaded();
    final m = mode.value;
    if (m == 'off') return null;
    final key = m == 'multi' ? _multiKeys[(_multiIdx++) % _multiKeys.length] : m;
    switch (key) {
      case 'cyan':
        return TapBlinkColors(
          isLight ? const Color(0xFFCCF7FF) : const Color(0xFF0E3D56),
          const Color(0xFF00B4D8),
          const Color(0x8C00B4D8),
        );
      case 'emerald':
        return TapBlinkColors(
          isLight ? const Color(0xFFCCFBE1) : const Color(0xFF0C4232),
          const Color(0xFF10B981),
          const Color(0x8C10B981),
        );
      case 'violet':
        return TapBlinkColors(
          isLight ? const Color(0xFFEDE9FE) : const Color(0xFF311D6B),
          const Color(0xFF8B5CF6),
          const Color(0x8C8B5CF6),
        );
      case 'gold':
      default:
        return TapBlinkColors(
          isLight ? const Color(0xFFFFF099) : const Color(0xFF3B3410),
          const Color(0xFFF4B400),
          const Color(0x8CF4B400),
        );
    }
  }
}
