import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dark / Light theme + Reading mode (Normal / Sepia / Night) + Font size controller.
/// Student ka choice phone me save rehta hai (SharedPreferences).
class AppTheme {
  AppTheme._();

  /// true = Light theme (default), false = Dark theme.
  static final ValueNotifier<bool> light = ValueNotifier<bool>(true);

  /// Reading mode: 'normal' | 'sepia' | 'night'
  static final ValueNotifier<String> readMode = ValueNotifier<String>('normal');

  /// Font size percentage: 85, 100, 115, 130, 150
  static final ValueNotifier<int> fontPercent = ValueNotifier<int>(100);

  static const List<int> fontSteps = <int>[85, 100, 115, 130, 150];

  static bool get isLight => light.value;
  static bool get isSepia => readMode.value == 'sepia';
  static bool get isNight => readMode.value == 'night';
  static bool get isNormal => readMode.value == 'normal';

  /// Effective light surface? True for normal Light mode and Sepia mode.
  static bool get effectiveLight => isSepia || (isNormal && isLight);

  /// Light theme ka MASTER SWITCH.
  static const bool enabled = true;

  static const String _prefKey = 'theme_is_light';
  static const String _prefReadMode = 'ysh_read_mode';
  static const String _prefFont = 'ysh_read_font';

  /// App start par (runApp se pehle) saved choices padhta hai.
  static Future<void> load() async {
    if (!enabled) {
      light.value = false;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (enabled) {
        light.value = prefs.getBool(_prefKey) ?? true;
      }
      final rm = prefs.getString(_prefReadMode) ?? 'normal';
      readMode.value = (rm == 'sepia' || rm == 'night') ? rm : 'normal';
      final fp = prefs.getInt(_prefFont) ?? 100;
      fontPercent.value = fontSteps.contains(fp) ? fp : 100;
    } catch (_) {
      // Defaults stay active.
    }
  }

  /// Dark <-> Light badalta hai (Normal mode me).
  static Future<void> toggle() async {
    light.value = !light.value;
    if (readMode.value != 'normal') {
      readMode.value = 'normal';
    }
    _rebuildEverything();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, light.value);
      await prefs.setString(_prefReadMode, 'normal');
    } catch (_) {}
  }

  /// Reading mode badalta hai: 'normal' | 'sepia' | 'night'.
  static Future<void> setReadMode(String mode) async {
    final clean = (mode == 'sepia' || mode == 'night') ? mode : 'normal';
    if (readMode.value == clean) return;
    readMode.value = clean;
    _rebuildEverything();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefReadMode, clean);
    } catch (_) {}
  }

  /// Font size percentage set karta hai (85, 100, 115, 130, 150).
  static Future<void> setFontPercent(int pct) async {
    final clean = fontSteps.contains(pct) ? pct : 100;
    if (fontPercent.value == clean) return;
    fontPercent.value = clean;
    _rebuildEverything();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefFont, clean);
    } catch (_) {}
  }

  // Har widget ko dobara draw karwata hai (const widgets bhi), taaki sab
  // screens naye colours utha lein. State (scroll, tab, typed text) safe rehta hai.
  static void _rebuildEverything() {
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
  }
}

/// Saare colours ek jagah. Dark, Light, Sepia aur Night (warm dark) modes.
class AppC {
  AppC._();

  static bool get _l => AppTheme.light.value;
  static String get _rm => AppTheme.readMode.value;

  static Color _p(Color dark, Color light) {
    if (_rm == 'sepia') return light;
    if (_rm == 'night') return dark;
    return _l ? light : dark;
  }

  static Color _m(Color dark, Color light, Color sepia, Color night) {
    if (_rm == 'sepia') return sepia;
    if (_rm == 'night') return night;
    return _l ? light : dark;
  }

  // ---- Surfaces ----
  static Color get bg => _m(const Color(0xFF050B24), const Color(0xFFFFFFFF), const Color(0xFFF4ECD8), const Color(0xFF16130F));
  static Color get card => _m(const Color(0xFF081136), const Color(0xFFF4F6FF), const Color(0xFFECE0C3), const Color(0xFF201B15));
  static Color get card2 => _m(const Color(0xFF101D57), const Color(0xFFE8ECFF), const Color(0xFFE3D4B0), const Color(0xFF2A231A));
  static Color get cardA60 => _m(const Color(0x99081136), const Color(0x99F4F6FF), const Color(0xB3ECE0C3), const Color(0xB3201B15));
  static Color get cardA80 => _m(const Color(0xCC081136), const Color(0xCCF4F6FF), const Color(0xD9ECE0C3), const Color(0xD9201B15));
  static Color get tile => _m(const Color(0xFF080E2A), const Color(0xFFFFFFFF), const Color(0xFFF8F1DE), const Color(0xFF1C1712));
  static Color get panel => _m(const Color(0xFF0D1A4D), const Color(0xFFEEF1FF), const Color(0xFFE7D9B8), const Color(0xFF241E17));
  static Color get chip => _m(const Color(0xFF192B72), const Color(0xFFE3E8FF), const Color(0xFFDFCFA9), const Color(0xFF30281E));
  static Color get soft => _m(const Color(0xFF1D3184), const Color(0xFFD6DCF7), const Color(0xFFD9C79E), const Color(0xFF352C21));
  static Color get line => _m(const Color(0xFF16276A), const Color(0xFFC5CEF5), const Color(0xFFD3C19A), const Color(0xFF3A3124));
  static Color get coal => _m(const Color(0xFF0A0A0A), const Color(0xFFC5CEF5), const Color(0xFFD3C19A), const Color(0xFF16130F));
  static Color get divider => _m(Colors.grey, const Color(0xFFD0D7F5), const Color(0xFFD3C19A), const Color(0xFF3A3124));
  static Color get divider2 => _m(const Color(0xFF2A2D3A), const Color(0xFFD0D7F5), const Color(0xFFD3C19A), const Color(0xFF3A3124));
  static Color get line2 => _m(Colors.grey.shade800, const Color(0xFFC5CEF5), const Color(0xFFD3C19A), const Color(0xFF3A3124));
  static Color get dotOff => _m(Colors.grey.shade700, const Color(0xFFB4BBEA), const Color(0xFFBBA882), const Color(0xFF5A4E3F));

  // ---- Top bar / bottom bar ----
  /// Light theme me top bar aur bottom bar ka navy (image wala colour).
  static const Color navy = Color(0xFF000066);
  static Color get appBar => _m(Colors.transparent, navy, const Color(0xFF5B4631), const Color(0xFF1E1913));
  static Color get navBar => _m(const Color(0xE60A1440), navy, const Color(0xFF5B4631), const Color(0xFF1E1913));
  static Color get navLine => _m(const Color(0xFF16276A), const Color(0xFF1F1F8A), const Color(0xFF70583F), const Color(0xFF3A3124));
  static Color get navInactive => _m(Colors.grey, const Color(0xFFB4BBEA), const Color(0xFFDCCCAE), const Color(0xFF9A8E78));

  // ---- Text / icons ----
  static Color get text => _m(Colors.white, const Color(0xFF0B1240), const Color(0xFF3B2F1E), const Color(0xFFE6DCC8));
  static Color get text70 => _m(Colors.white70, const Color(0xFF3A4270), const Color(0xFF5A4A33), const Color(0xFFC9BDA5));
  static Color get text60 => _m(Colors.white60, const Color(0xFF454D78), const Color(0xFF66563E), const Color(0xFFB8AC95));
  static Color get text54 => _m(Colors.white54, const Color(0xFF565E86), const Color(0xFF726149), const Color(0xFFA89C85));
  static Color get text38 => _m(Colors.white38, const Color(0xFF6B7396), const Color(0xFF8A7A61), const Color(0xFF857A66));
  static Color get text30 => _m(Colors.white30, const Color(0xFF8A92B5), const Color(0xFF9C8D73), const Color(0xFF736855));
  static Color get text24 => _m(Colors.white24, const Color(0xFFB4BCE6), const Color(0xFFC8B794), const Color(0xFF4F4536));
  static Color get text12 => _m(Colors.white12, const Color(0xFFD6DCF7), const Color(0xFFD9C9A5), const Color(0xFF3A3124));
  static Color get muted => _m(Colors.grey, const Color(0xFF5B6385), const Color(0xFF7A6A52), const Color(0xFF9A8E78));
  static Color get mutedBlue => _m(const Color(0xFF9AA3C7), const Color(0xFF5B6385), const Color(0xFF7A6A52), const Color(0xFF9A8E78));
  static Color get textSoft => _m(const Color(0xFFD7DCF2), const Color(0xFF28305E), const Color(0xFF4A3B27), const Color(0xFFD6CBB5));
  static Color get textSoft2 => _m(const Color(0xFFDDE3FF), const Color(0xFF28305E), const Color(0xFF4A3B27), const Color(0xFFD6CBB5));

  // ---- Yellow / Accent ----
  static Color get accent => _m(const Color(0xFFFFFF29), const Color(0xFF1A3BCC), const Color(0xFF8A4F08), const Color(0xFFE8C266));
  static Color get mid => _m(const Color(0xFFFFFF29), const Color(0xFFB45F06), const Color(0xFF9A5408), const Color(0xFFE8C266));
  static Color get gold => _m(const Color(0xFFFFFF29), const Color(0xFFFFD400), const Color(0xFFE5B84B), const Color(0xFFE5C158));
  static Color get goldWash => _m(const Color(0x22FFFF29), const Color(0x55FFD400), const Color(0x44E5B84B), const Color(0x2AE5C158));
  static Color get goldWash2 => _m(const Color(0x33FFFF29), const Color(0x77FFD400), const Color(0x66E5B84B), const Color(0x3DE5C158));
  /// Yellow fill ke upar ka gehra text (sabhi themes me same).
  static const Color onGold = Color(0xFF081136);

  // ---- Status colours ----
  static Color get red => _p(Colors.redAccent, const Color(0xFFC62828));
  static Color get redDeep => _p(Colors.red, const Color(0xFFC62828));
  static Color get green => _p(Colors.greenAccent, const Color(0xFF1B7A3E));
  static Color get greenDeep => _p(Colors.green, const Color(0xFF1B7A3E));
  static Color get orange => _p(Colors.orangeAccent, const Color(0xFFD84315));
  static Color get sky => _p(Colors.lightBlueAccent, const Color(0xFF0277BD));
  static Color get amber => _p(Colors.amber, const Color(0xFFB45F06));
  static Color get redText => _p(const Color(0xFFFF5252), const Color(0xFFC62828));
  static Color get greenWash => _p(const Color(0x2269F0AE), const Color(0x221B7A3E));
  static Color get redWash => _p(const Color(0x22FF5252), const Color(0x1AC62828));
  static Color get orangeWash => _p(const Color(0x33FF9800), const Color(0x22D84315));
  static Color get glass33 => _m(const Color(0x33FFFFFF), const Color(0xFFC5CEF5), const Color(0xFFD3C19A), const Color(0xFF3A3124));
  static Color get glass22 => _m(const Color(0x22FFFFFF), const Color(0xFFD6DCF7), const Color(0xFFDECFA9), const Color(0xFF332B20));
  static Color get tileBorder => _m(const Color(0x66FFE81F), const Color(0xFFC5CEF5), const Color(0xFFD3C19A), const Color(0xFF3A3124));
  static Color get softYellowText => _m(const Color(0xFFFFFF2E), const Color(0xFF1A3BCC), const Color(0xFF8A4F08), const Color(0xFFE8C266));

  // ---- Brand buttons (white text safe in both themes) ----
  static Color get telegram => _p(const Color(0xFF2AABEE), const Color(0xFF0F7BB8));
  static Color get whatsapp => _p(const Color(0xFF25D366), const Color(0xFF0E7C3F));
  static Color get youtube => _p(const Color(0xFFFF0000), const Color(0xFFD32F2F));
  static Color get instagram => _p(const Color(0xFFD6249F), const Color(0xFFB5177F));
  static Color get facebook => _p(const Color(0xFF1877F2), const Color(0xFF1259B8));
}
