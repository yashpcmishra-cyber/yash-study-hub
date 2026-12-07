import 'dart:math' as math;
import 'package:flutter/material.dart';

enum _FestFx {
  snow,
  flames,
  tricolor,
  gulal,
  fireworks,
  crescent,
  petals,
  focus,
}

class _FestTheme {
  final String ico;
  final String tag;
  final String wish;
  final String sub;
  final List<Color> bg;
  final Color rim;
  final Color spot;
  final List<Color> medalBg;
  final Color medalGlow;
  final _FestFx fx;
  final List<Color> cols;
  final bool tricolor;

  const _FestTheme({
    required this.ico,
    required this.tag,
    required this.wish,
    required this.sub,
    required this.bg,
    required this.rim,
    required this.spot,
    required this.medalBg,
    required this.medalGlow,
    required this.fx,
    required this.cols,
    this.tricolor = false,
  });
}

Color _a(Color c, double opacity) =>
    c.withAlpha((opacity.clamp(0.0, 1.0) * 255).round());

/// Slim Cinematic 3D Animated Festival & Celebration Welcome Card (0 Firestore reads/writes).
/// Automatically switches theme & particle animation on Indian festivals, National days,
/// and India-celebrated International days, with full-width Wish + Student Name and
/// a compact top-right ID Card button.
class FestivalWelcomeCard extends StatefulWidget {
  final String studentName;
  final VoidCallback onOpenIdCard;

  const FestivalWelcomeCard({
    super.key,
    required this.studentName,
    required this.onOpenIdCard,
  });

  @override
  State<FestivalWelcomeCard> createState() => _FestivalWelcomeCardState();
}

class _FestivalWelcomeCardState extends State<FestivalWelcomeCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  late _FestTheme _theme;
  final List<_Particle> _particles = [];
  final math.Random _rng = math.Random();
  Size _lastSize = Size.zero;
  int _frame = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _theme = _resolveTodayTheme(DateTime.now());
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..addListener(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      if (_ctrl.isAnimating) _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final fresh = _resolveTodayTheme(DateTime.now());
      if (fresh.tag != _theme.tag ||
          fresh.wish != _theme.wish ||
          fresh.fx != _theme.fx) {
        setState(() {
          _theme = fresh;
          _lastSize = Size.zero;
          _particles.clear();
        });
      }
      final reduce = mounted && MediaQuery.disableAnimationsOf(context);
      if (!reduce && !_ctrl.isAnimating) _ctrl.repeat();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_ctrl.isAnimating) _ctrl.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose();
    super.dispose();
  }

  static _FestTheme _resolveTodayTheme(DateTime now) {
    final y = now.year;
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final ymd = '$y-$m-$d';
    final md = '$m-$d';

    const mov = <String, String>{
      '2026-01-23': 'teachers',
      '2027-02-11': 'teachers',
      '2026-02-15': 'shiv',
      '2027-03-06': 'shiv',
      '2026-03-03': 'holi',
      '2026-03-04': 'holi',
      '2027-03-22': 'holi',
      '2026-03-20': 'eid',
      '2026-03-21': 'eid',
      '2027-03-10': 'eid',
      '2026-03-27': 'dussehra',
      '2027-04-15': 'dussehra',
      '2026-05-27': 'eid',
      '2027-05-17': 'eid',
      '2026-08-28': 'rakhi',
      '2027-08-17': 'rakhi',
      '2026-09-04': 'janm',
      '2027-08-25': 'janm',
      '2026-09-14': 'ganesh',
      '2027-09-04': 'ganesh',
      '2026-10-20': 'dussehra',
      '2027-10-10': 'dussehra',
      '2026-11-08': 'diwali',
      '2026-11-09': 'diwali',
      '2027-10-29': 'diwali',
      '2026-11-11': 'diwali',
      '2027-10-31': 'diwali',
      '2026-11-24': 'teachers',
      '2027-11-14': 'teachers',
    };

    const fix = <String, String>{
      '01-01': 'newyear',
      '01-12': 'youth',
      '01-14': 'sankranti',
      '01-15': 'sankranti',
      '01-26': 'republic',
      '02-14': 'valentine',
      '02-28': 'science',
      '03-08': 'women',
      '04-14': 'constit',
      '04-22': 'earth',
      '06-05': 'earth',
      '06-21': 'yoga',
      '08-15': 'indep',
      '09-05': 'teachers',
      '10-02': 'gandhi',
      '11-14': 'children',
      '11-26': 'constit',
      '12-24': 'christmas',
      '12-25': 'christmas',
      '12-31': 'newyear',
    };

    final key = mov[ymd] ?? fix[md];
    if (key != null) {
      final fest = _festivalByKey(key, y);
      if (fest != null) return fest;
    }

    final hr = now.hour;
    final String ico;
    final String wish;
    final String sub;
    if (hr >= 5 && hr < 12) {
      ico = '☀️';
      wish = 'Good Morning';
      sub = 'New day, new target — crack today\'s goal! | नया दिन, नया लक्ष्य!';
    } else if (hr >= 12 && hr < 17) {
      ico = '🌤️';
      wish = 'Good Afternoon';
      sub = 'A 15-min revision boosts your rank! | 15 मिनट रिवीज़न रैंक बढ़ाता है!';
    } else if (hr >= 17 && hr < 22) {
      ico = '🌆';
      wish = 'Good Evening';
      sub = 'Take a Mock Test or Daily Quiz! | शाम को मॉक टेस्ट या क्विज़ दें!';
    } else {
      ico = '🌙';
      wish = 'Late Night Warrior';
      sub = 'Quiet night study builds toppers! | शांत रात की मेहनत सबसे ज़्यादा याद रहती है!';
    }

    return _FestTheme(
      ico: ico,
      tag: '✨ WELCOME BACK',
      wish: wish,
      sub: sub,
      bg: const [Color(0xFF000066), Color(0xFF1A3BCC)],
      rim: const Color(0x7AFFD400),
      spot: const Color(0x4760A5FA),
      medalBg: const [Color(0xFFFFFFFF), Color(0xFF93C5FD), Color(0xFF1D4ED8)],
      medalGlow: const Color(0x8C60A5FA),
      fx: _FestFx.focus,
      cols: const [Color(0xFF93C5FD), Color(0xFFFFD400), Color(0xFFFFFFFF)],
    );
  }

  static _FestTheme? _festivalByKey(String k, int year) {
    switch (k) {
      case 'diwali':
        return const _FestTheme(
          ico: '🪔',
          tag: '✨ SHUBH DEEPAVALI',
          wish: 'Happy Diwali',
          sub: 'शुभ दीपावली! May your hard work shine bright.',
          bg: [Color(0xFF6E3206), Color(0xFF2B1003), Color(0xFF120602)],
          rim: Color(0xA6FFCC33),
          spot: Color(0x61FFBE28),
          medalBg: [Color(0xFFFFF7CC), Color(0xFFF59E0B), Color(0xFF92400E)],
          medalGlow: Color(0xB8FFBE00),
          fx: _FestFx.flames,
          cols: [
            Color(0xFFFFD400),
            Color(0xFFFF9F1C),
            Color(0xFFFFF3B0),
            Color(0xFFFF5722),
          ],
        );
      case 'republic':
        return const _FestTheme(
          ico: '🇮🇳',
          tag: '🇮🇳 REPUBLIC DAY',
          wish: 'Happy Republic Day',
          sub: 'गणतंत्र दिवस की हार्दिक शुभकामनाएँ!',
          bg: [Color(0xFF4D2204), Color(0xFF0B1952), Color(0xFF07331B)],
          rim: Color(0xA6FF9933),
          spot: Color(0x47FFB450),
          medalBg: [Color(0xFFFFFFFF), Color(0xFFDBEAFE), Color(0xFF1D4ED8)],
          medalGlow: Color(0x94FF9933),
          fx: _FestFx.tricolor,
          cols: [Color(0xFFFF9933), Color(0xFFFFFFFF), Color(0xFF138808)],
          tricolor: true,
        );
      case 'indep':
        return const _FestTheme(
          ico: '🇮🇳',
          tag: '🇮🇳 INDEPENDENCE DAY',
          wish: 'Happy Independence Day',
          sub: 'स्वतंत्रता दिवस की हार्दिक शुभकामनाएँ! जय हिंद!',
          bg: [Color(0xFF4D2204), Color(0xFF0B1952), Color(0xFF07331B)],
          rim: Color(0xA6FF9933),
          spot: Color(0x47FFB450),
          medalBg: [Color(0xFFFFFFFF), Color(0xFFDBEAFE), Color(0xFF1D4ED8)],
          medalGlow: Color(0x94FF9933),
          fx: _FestFx.tricolor,
          cols: [Color(0xFFFF9933), Color(0xFFFFFFFF), Color(0xFF138808)],
          tricolor: true,
        );
      case 'holi':
        return const _FestTheme(
          ico: '🎨',
          tag: '🌈 FESTIVAL OF COLOURS',
          wish: 'Happy Holi',
          sub: 'होली की हार्दिक शुभकामनाएँ! रंगों भरा उज्ज्वल भविष्य।',
          bg: [Color(0xFF4A0E3A), Color(0xFF172554), Color(0xFF3B2A06)],
          rim: Color(0xA6F472B6),
          spot: Color(0x52EC4899),
          medalBg: [Color(0xFFFCE7F3), Color(0xFFEC4899), Color(0xFF701A75)],
          medalGlow: Color(0xA6EC4899),
          fx: _FestFx.gulal,
          cols: [
            Color(0xFFF472B6),
            Color(0xFF38BDF8),
            Color(0xFFFACC15),
            Color(0xFF34D399),
            Color(0xFFC084FC),
          ],
        );
      case 'christmas':
        return const _FestTheme(
          ico: '🎄',
          tag: '❄️ MERRY CHRISTMAS',
          wish: 'Merry Christmas',
          sub: 'क्रिसमस की हार्दिक शुभकामनाएँ! Joy, peace & success.',
          bg: [Color(0xFF0B3B24), Color(0xFF0F172A), Color(0xFF5C1018)],
          rim: Color(0x9EF87171),
          spot: Color(0x38FFFFFF),
          medalBg: [Color(0xFFDCFCE7), Color(0xFF16A34A), Color(0xFF14532D)],
          medalGlow: Color(0x944ADE80),
          fx: _FestFx.snow,
          cols: [Color(0xFFFFFFFF), Color(0xFFE0F2FE), Color(0xFFFEF08A)],
        );
      case 'newyear':
        return _FestTheme(
          ico: '🎆',
          tag: '🎯 HAPPY NEW YEAR $year',
          wish: 'Happy New Year',
          sub: 'नव वर्ष की शुभकामनाएँ! This year is YOUR selection year.',
          bg: const [Color(0xFF1E1B6B), Color(0xFF090D2E), Color(0xFF04071A)],
          rim: const Color(0x99FFD400),
          spot: const Color(0x616366F1),
          medalBg: const [
            Color(0xFFFEF9C3),
            Color(0xFFEAB308),
            Color(0xFF4338CA),
          ],
          medalGlow: const Color(0xA6FACC15),
          fx: _FestFx.fireworks,
          cols: const [
            Color(0xFFFFD400),
            Color(0xFF38BDF8),
            Color(0xFFF472B6),
            Color(0xFF4ADE80),
          ],
        );
      case 'dussehra':
        return const _FestTheme(
          ico: '🏹',
          tag: '✨ VIJAYADASHAMI',
          wish: 'Happy Dussehra',
          sub: 'विजयादशमी की शुभकामनाएँ! हर लक्ष्य पर जीत हासिल करें।',
          bg: [Color(0xFF7C2D12), Color(0xFF331005), Color(0xFF140602)],
          rim: Color(0xA6FB923C),
          spot: Color(0x59F97316),
          medalBg: [Color(0xFFFFEDD5), Color(0xFFEA580C), Color(0xFF7C2D12)],
          medalGlow: Color(0xA6F97316),
          fx: _FestFx.flames,
          cols: [Color(0xFFFB923C), Color(0xFFFACC15), Color(0xFFFDE047)],
        );
      case 'eid':
        return const _FestTheme(
          ico: '🌙',
          tag: '✨ EID MUBARAK',
          wish: 'Eid Mubarak',
          sub: 'ईद मुबारक! Wishing you peace, prosperity & success.',
          bg: [Color(0xFF064E3B), Color(0xFF022C22), Color(0xFF041715)],
          rim: Color(0x99FACC15),
          spot: Color(0x4D34D399),
          medalBg: [Color(0xFFFEF9C3), Color(0xFF10B981), Color(0xFF064E3B)],
          medalGlow: Color(0x9934D399),
          fx: _FestFx.crescent,
          cols: [Color(0xFFFDE047), Color(0xFFFEF9C3), Color(0xFF34D399)],
        );
      case 'rakhi':
        return const _FestTheme(
          ico: '🌸',
          tag: '🌸 RAKSHA BANDHAN',
          wish: 'Happy Raksha Bandhan',
          sub: 'रक्षाबंधन की हार्दिक शुभकामनाएँ!',
          bg: [Color(0xFF701A75), Color(0xFF3B0764), Color(0xFF1E1B4B)],
          rim: Color(0x99F9A8D4),
          spot: Color(0x52F472B6),
          medalBg: [Color(0xFFFDF2F8), Color(0xFFF472B6), Color(0xFF9D174D)],
          medalGlow: Color(0x99F472B6),
          fx: _FestFx.petals,
          cols: [
            Color(0xFFF9A8D4),
            Color(0xFFFBCFE8),
            Color(0xFFFDE047),
            Color(0xFFE879F9),
          ],
        );
      case 'ganesh':
        return const _FestTheme(
          ico: '🐘',
          tag: '✨ GANESH CHATURTHI',
          wish: 'Ganpati Bappa Morya',
          sub: 'गणेश चतुर्थी की शुभकामनाएँ! बुद्धि और सफलता का आशीर्वाद।',
          bg: [Color(0xFF7C2D12), Color(0xFF451A03), Color(0xFF1C0A02)],
          rim: Color(0xA6FBBF24),
          spot: Color(0x57FB923C),
          medalBg: [Color(0xFFFEF3C7), Color(0xFFF97316), Color(0xFF9A3412)],
          medalGlow: Color(0x9EFB923C),
          fx: _FestFx.flames,
          cols: [Color(0xFFFBBF24), Color(0xFFFB923C), Color(0xFFFFF7ED)],
        );
      case 'teachers':
        return const _FestTheme(
          ico: '📚',
          tag: '🙏 TEACHERS\' DAY',
          wish: 'Happy Teachers\' Day',
          sub: 'शिक्षक दिवस की शुभकामनाएँ! ज्ञान ही सबसे बड़ी शक्ति है।',
          bg: [Color(0xFF5C4308), Color(0xFF241904), Color(0xFF110C02)],
          rim: Color(0x99FACC15),
          spot: Color(0x4DFACC15),
          medalBg: [Color(0xFFFEF9C3), Color(0xFFCA8A04), Color(0xFF713F12)],
          medalGlow: Color(0x94FACC15),
          fx: _FestFx.petals,
          cols: [Color(0xFFFDE047), Color(0xFFFEF9C3), Color(0xFFFBBF24)],
        );
      case 'women':
        return const _FestTheme(
          ico: '💐',
          tag: '✨ WOMEN\'S DAY',
          wish: 'Happy Women\'s Day',
          sub: 'अंतर्राष्ट्रीय महिला दिवस की शुभकामनाएँ! Celebrate strength.',
          bg: [Color(0xFF4C1D95), Color(0xFF831843)],
          rim: Color(0x99F472B6),
          spot: Color(0x4DE879F9),
          medalBg: [Color(0xFFFCE7F3), Color(0xFFC026D3), Color(0xFF4C1D95)],
          medalGlow: Color(0x94E879F9),
          fx: _FestFx.petals,
          cols: [Color(0xFFF9A8D4), Color(0xFFE879F9), Color(0xFFFFFFFF)],
        );
      case 'yoga':
        return const _FestTheme(
          ico: '🧘',
          tag: '☀️ INTERNATIONAL YOGA DAY',
          wish: 'Happy Yoga Day',
          sub: 'अंतर्राष्ट्रीय योग दिवस! Healthy mind, sharper focus.',
          bg: [Color(0xFF0C4A6E), Color(0xFF065F46)],
          rim: Color(0x8C6EE7B7),
          spot: Color(0x4D38BDF8),
          medalBg: [Color(0xFFECFEFF), Color(0xFF10B981), Color(0xFF0C4A6E)],
          medalGlow: Color(0x8C34D399),
          fx: _FestFx.petals,
          cols: [Color(0xFF6EE7B7), Color(0xFF7DD3FC), Color(0xFFFDE047)],
        );
      case 'earth':
        return const _FestTheme(
          ico: '🌍',
          tag: '🌱 EARTH / ENVIRONMENT DAY',
          wish: 'Save Our Planet',
          sub: 'पर्यावरण संरक्षण का संकल्प लें — Green Earth, Bright Future!',
          bg: [Color(0xFF064E3B), Color(0xFF0C4A6E)],
          rim: Color(0x8C4ADE80),
          spot: Color(0x4D34D399),
          medalBg: [Color(0xFFDCFCE7), Color(0xFF16A34A), Color(0xFF0369A1)],
          medalGlow: Color(0x8C4ADE80),
          fx: _FestFx.petals,
          cols: [Color(0xFF4ADE80), Color(0xFF86EFAC), Color(0xFF38BDF8)],
        );
      case 'gandhi':
        return const _FestTheme(
          ico: '🕊️',
          tag: '🇮🇳 GANDHI JAYANTI',
          wish: 'Gandhi Jayanti',
          sub: 'गांधी जयंती की शुभकामनाएँ! सत्य और अहिंसा का मार्ग।',
          bg: [Color(0xFF4D2204), Color(0xFF0B1952), Color(0xFF07331B)],
          rim: Color(0x8CFF9933),
          spot: Color(0x38FFFFFF),
          medalBg: [Color(0xFFFFFFFF), Color(0xFFE2E8F0), Color(0xFF334155)],
          medalGlow: Color(0x73FFFFFF),
          fx: _FestFx.tricolor,
          cols: [Color(0xFFFF9933), Color(0xFFFFFFFF), Color(0xFF138808)],
          tricolor: true,
        );
      case 'sankranti':
        return const _FestTheme(
          ico: '🪁',
          tag: '☀️ MAKAR SANKRANTI / PONGAL',
          wish: 'Happy Makar Sankranti',
          sub: 'मकर संक्रांति और पोंगल की शुभकामनाएँ! Aim high like a kite.',
          bg: [Color(0xFF78350F), Color(0xFF1E3A8A)],
          rim: Color(0x99FBBF24),
          spot: Color(0x52FBBF24),
          medalBg: [Color(0xFFFEF3C7), Color(0xFFF59E0B), Color(0xFF1D4ED8)],
          medalGlow: Color(0x94FBBF24),
          fx: _FestFx.flames,
          cols: [Color(0xFFFBBF24), Color(0xFF38BDF8), Color(0xFFF472B6)],
        );
      case 'science':
        return const _FestTheme(
          ico: '🔬',
          tag: '🇮🇳 NATIONAL SCIENCE DAY',
          wish: 'National Science Day',
          sub: 'राष्ट्रीय विज्ञान दिवस! Curiosities build toppers.',
          bg: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF0C4A6E)],
          rim: Color(0x9938BDF8),
          spot: Color(0x4D38BDF8),
          medalBg: [Color(0xFFE0F2FE), Color(0xFF0284C7), Color(0xFF1E3A8A)],
          medalGlow: Color(0x9938BDF8),
          fx: _FestFx.focus,
          cols: [Color(0xFF38BDF8), Color(0xFFFFD400), Color(0xFFFFFFFF)],
        );
      case 'children':
        return const _FestTheme(
          ico: '🎈',
          tag: '✨ CHILDREN\'S DAY',
          wish: 'Happy Children\'s Day',
          sub: 'बाल दिवस की शुभकामनाएँ! Keep learning with curiosity.',
          bg: [Color(0xFF312E81), Color(0xFF9D174D)],
          rim: Color(0x8CFACC15),
          spot: Color(0x4DF472B6),
          medalBg: [Color(0xFFFEF9C3), Color(0xFFEC4899), Color(0xFF4338CA)],
          medalGlow: Color(0x94F472B6),
          fx: _FestFx.gulal,
          cols: [
            Color(0xFFFACC15),
            Color(0xFFF472B6),
            Color(0xFF38BDF8),
            Color(0xFF4ADE80),
          ],
        );
      case 'valentine':
        return const _FestTheme(
          ico: '❤️',
          tag: '✨ SPREAD KINDNESS',
          wish: 'Happy Valentine\'s Day',
          sub: 'Love your goals & stay consistent every day!',
          bg: [Color(0xFF881337), Color(0xFF4C0519)],
          rim: Color(0x99FB7185),
          spot: Color(0x52F43F5E),
          medalBg: [Color(0xFFFFE4E6), Color(0xFFE11D48), Color(0xFF881337)],
          medalGlow: Color(0x99F43F5E),
          fx: _FestFx.petals,
          cols: [Color(0xFFFDA4AF), Color(0xFFFB7185), Color(0xFFFECDD3)],
        );
      case 'shiv':
        return const _FestTheme(
          ico: '🔱',
          tag: '🙏 MAHA SHIVRATRI',
          wish: 'Har Har Mahadev',
          sub: 'महाशिवरात्रि की हार्दिक शुभकामनाएँ! शक्ति और धैर्य।',
          bg: [Color(0xFF1E1B4B), Color(0xFF0F172A), Color(0xFF020617)],
          rim: Color(0x99818CF8),
          spot: Color(0x596366F1),
          medalBg: [Color(0xFFE0E7FF), Color(0xFF4F46E5), Color(0xFF1E1B4B)],
          medalGlow: Color(0x99818CF8),
          fx: _FestFx.crescent,
          cols: [Color(0xFFE0E7FF), Color(0xFFA5B4FC), Color(0xFFFFD400)],
        );
      case 'janm':
        return const _FestTheme(
          ico: '🦚',
          tag: '✨ JANMASHTAMI',
          wish: 'Happy Janmashtami',
          sub: 'श्री कृष्ण जन्माष्टमी की हार्दिक शुभकामनाएँ!',
          bg: [Color(0xFF172554), Color(0xFF064E3B)],
          rim: Color(0x99FACC15),
          spot: Color(0x4D38BDF8),
          medalBg: [Color(0xFFFEF9C3), Color(0xFF0EA5E9), Color(0xFF1E3A8A)],
          medalGlow: Color(0x9938BDF8),
          fx: _FestFx.crescent,
          cols: [Color(0xFFFDE047), Color(0xFF38BDF8), Color(0xFF34D399)],
        );
      case 'constit':
        return const _FestTheme(
          ico: '⚖️',
          tag: '🇮🇳 CONSTITUTION DAY',
          wish: 'Samvidhan Diwas',
          sub: 'संविधान दिवस की शुभकामनाएँ! Know your rights & Polity.',
          bg: [Color(0xFF1E3A8A), Color(0xFF0F172A)],
          rim: Color(0x8CFFD400),
          spot: Color(0x40FFD400),
          medalBg: [Color(0xFFFEF9C3), Color(0xFFD97706), Color(0xFF1E3A8A)],
          medalGlow: Color(0x8CFACC15),
          fx: _FestFx.tricolor,
          cols: [Color(0xFFFF9933), Color(0xFFFFFFFF), Color(0xFF138808)],
          tricolor: true,
        );
      case 'youth':
        return const _FestTheme(
          ico: '🔥',
          tag: '🇮🇳 NATIONAL YOUTH DAY',
          wish: 'National Youth Day',
          sub: 'उठो, जागो और तब तक मत रुको जब तक लक्ष्य प्राप्त न हो जाए!',
          bg: [Color(0xFF7C2D12), Color(0xFF1E1B4B)],
          rim: Color(0x99FB923C),
          spot: Color(0x4DFB923C),
          medalBg: [Color(0xFFFFEDD5), Color(0xFFEA580C), Color(0xFF312E81)],
          medalGlow: Color(0x94FB923C),
          fx: _FestFx.flames,
          cols: [Color(0xFFFB923C), Color(0xFFFDE047), Color(0xFFFFFFFF)],
        );
      default:
        return null;
    }
  }

  void _ensureParticles(Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (_particles.isNotEmpty &&
        (_lastSize.width - size.width).abs() < 4 &&
        (_lastSize.height - size.height).abs() < 4) {
      return;
    }
    _lastSize = size;
    _particles.clear();
    if (_theme.fx == _FestFx.fireworks) {
      _spawnBurst(size);
      _spawnBurst(size);
      return;
    }
    final int count;
    switch (_theme.fx) {
      case _FestFx.snow:
        count = 16;
      case _FestFx.flames:
        count = 16;
      case _FestFx.tricolor:
        count = 16;
      case _FestFx.gulal:
        count = 10;
      case _FestFx.crescent:
        count = 13;
      case _FestFx.petals:
        count = 15;
      case _FestFx.focus:
        count = 9;
      case _FestFx.fireworks:
        count = 0;
    }
    for (int i = 0; i < count; i++) {
      _particles.add(_makeParticle(size, randomY: true));
    }
  }

  void _spawnBurst(Size s) {
    final cx = s.width * (0.22 + _rng.nextDouble() * 0.68);
    final cy = s.height * (0.2 + _rng.nextDouble() * 0.55);
    final col = _theme.cols[_rng.nextInt(_theme.cols.length)];
    for (int k = 0; k < 12; k++) {
      final ang = (math.pi * 2 * k) / 12 + (_rng.nextDouble() - 0.5) * 0.25;
      final spd = 0.8 + _rng.nextDouble() * 1.4;
      _particles.add(
        _Particle(
          x: cx,
          y: cy,
          px: cx,
          py: cy,
          vx: math.cos(ang) * spd,
          vy: math.sin(ang) * spd,
          r: 1.4,
          alpha: 1.0,
          col: col,
          life: 34 + _rng.nextInt(18),
          maxLife: 52,
        ),
      );
    }
  }

  _Particle _makeParticle(Size s, {required bool randomY}) {
    final col = _theme.cols[_rng.nextInt(_theme.cols.length)];
    switch (_theme.fx) {
      case _FestFx.snow:
        return _Particle(
          x: _rng.nextDouble() * s.width,
          y: randomY ? _rng.nextDouble() * s.height : -10,
          vx: (_rng.nextDouble() - 0.5) * 0.3,
          vy: 0.4 + _rng.nextDouble() * 0.55,
          r: 3.0 + _rng.nextDouble() * 4.2,
          alpha: 0.55 + _rng.nextDouble() * 0.4,
          rot: _rng.nextDouble() * math.pi,
          vrot: (_rng.nextDouble() - 0.5) * 0.04,
          phase: _rng.nextDouble() * 6.28,
          flag: _rng.nextDouble() > 0.35,
          col: col,
        );
      case _FestFx.flames:
        return _Particle(
          x: _rng.nextDouble() * s.width,
          y: randomY ? _rng.nextDouble() * s.height : s.height + 8,
          vx: (_rng.nextDouble() - 0.5) * 0.3,
          vy: -0.45 - _rng.nextDouble() * 0.75,
          r: 2.4 + _rng.nextDouble() * 3.2,
          alpha: 0.6 + _rng.nextDouble() * 0.4,
          phase: _rng.nextDouble() * 6.28,
          flag: _rng.nextDouble() > 0.65,
          col: col,
        );
      case _FestFx.tricolor:
        return _Particle(
          x: _rng.nextDouble() * s.width,
          y: randomY ? _rng.nextDouble() * s.height : -10,
          vx: 0.25 + _rng.nextDouble() * 0.45,
          vy: 0.35 + _rng.nextDouble() * 0.45,
          w: 6.0 + _rng.nextDouble() * 4.5,
          h: 3.0 + _rng.nextDouble() * 2.0,
          rot: _rng.nextDouble() * 6.28,
          vrot: 0.05 + _rng.nextDouble() * 0.07,
          flip: _rng.nextDouble() * 6.28,
          vflip: 0.08 + _rng.nextDouble() * 0.08,
          alpha: 0.72 + _rng.nextDouble() * 0.25,
          col: col,
        );
      case _FestFx.gulal:
        return _Particle(
          x: _rng.nextDouble() * s.width,
          y: _rng.nextDouble() * s.height,
          vx: (_rng.nextDouble() - 0.5) * 0.4,
          vy: (_rng.nextDouble() - 0.5) * 0.25,
          r: 4.0,
          maxR: 15.0 + _rng.nextDouble() * 17.0,
          grow: 0.16 + _rng.nextDouble() * 0.14,
          alpha: 0.42,
          col: col,
        );
      case _FestFx.crescent:
        return _Particle(
          x: _rng.nextDouble() * s.width,
          y: randomY ? _rng.nextDouble() * s.height : s.height + 10,
          vx: (_rng.nextDouble() - 0.5) * 0.2,
          vy: -0.22 - _rng.nextDouble() * 0.3,
          r: 3.8 + _rng.nextDouble() * 3.2,
          alpha: 0.55 + _rng.nextDouble() * 0.4,
          rot: (_rng.nextDouble() - 0.5) * 0.8,
          phase: _rng.nextDouble() * 6.28,
          flag: _rng.nextDouble() > 0.55,
          col: col,
        );
      case _FestFx.petals:
        return _Particle(
          x: _rng.nextDouble() * s.width,
          y: randomY ? _rng.nextDouble() * s.height : -10,
          vx: 0.2 + _rng.nextDouble() * 0.35,
          vy: 0.35 + _rng.nextDouble() * 0.45,
          r: 3.8 + _rng.nextDouble() * 3.2,
          rot: _rng.nextDouble() * 6.28,
          vrot: (_rng.nextDouble() - 0.5) * 0.05,
          phase: _rng.nextDouble() * 6.28,
          alpha: 0.6 + _rng.nextDouble() * 0.35,
          col: col,
        );
      case _FestFx.focus:
      case _FestFx.fireworks:
        return _Particle(
          x: _rng.nextDouble() * s.width,
          y: _rng.nextDouble() * s.height,
          vx: 0.15 + _rng.nextDouble() * 0.2,
          vy: -0.08 - _rng.nextDouble() * 0.12,
          r: 2.0 + _rng.nextDouble() * 2.4,
          phase: _rng.nextDouble() * 6.28,
          alpha: 0.25 + _rng.nextDouble() * 0.35,
          col: col,
        );
    }
  }

  void _tick() {
    if (_lastSize == Size.zero) return;
    _frame++;
    final s = _lastSize;
    if (_theme.fx == _FestFx.fireworks) {
      if (_frame % 36 == 0 && _particles.length < 44) {
        _spawnBurst(s);
      }
      for (int i = _particles.length - 1; i >= 0; i--) {
        final p = _particles[i];
        p.px = p.x;
        p.py = p.y;
        p.x += p.vx;
        p.y += p.vy;
        p.vy += 0.028;
        p.life--;
        p.alpha = math.max(0.0, p.life / p.maxLife);
        if (p.life <= 0) {
          _particles.removeAt(i);
        }
      }
      return;
    }

    for (int i = 0; i < _particles.length; i++) {
      final p = _particles[i];
      switch (_theme.fx) {
        case _FestFx.snow:
          p.y += p.vy;
          p.x += p.vx + math.sin(_frame * 0.03 + p.phase) * 0.35;
          p.rot += p.vrot;
          if (p.y > s.height + 12 || p.x < -14 || p.x > s.width + 14) {
            _particles[i] = _makeParticle(s, randomY: false);
          }
        case _FestFx.flames:
          p.y += p.vy;
          p.x += p.vx + math.sin(_frame * 0.06 + p.phase) * 0.4;
          if (p.y < -12) {
            _particles[i] = _makeParticle(s, randomY: false);
          }
        case _FestFx.tricolor:
          p.x += p.vx;
          p.y += p.vy;
          p.rot += p.vrot;
          p.flip += p.vflip;
          if (p.y > s.height + 12 || p.x > s.width + 14) {
            _particles[i] = _makeParticle(s, randomY: false);
          }
        case _FestFx.gulal:
          p.x += p.vx;
          p.y += p.vy;
          p.r += p.grow;
          if (p.r >= p.maxR) {
            _particles[i] = _makeParticle(s, randomY: false);
          }
        case _FestFx.crescent:
          p.y += p.vy;
          p.x += p.vx;
          if (p.y < -12) {
            _particles[i] = _makeParticle(s, randomY: false);
          }
        case _FestFx.petals:
          p.y += p.vy;
          p.x += p.vx + math.sin(_frame * 0.04 + p.phase) * 0.45;
          p.rot += p.vrot;
          if (p.y > s.height + 12 || p.x > s.width + 14) {
            _particles[i] = _makeParticle(s, randomY: false);
          }
        case _FestFx.focus:
        case _FestFx.fireworks:
          p.x += p.vx;
          p.y += p.vy;
          if (p.x > s.width + 10) p.x = -8;
          if (p.y < -10) p.y = s.height + 8;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final name = widget.studentName.trim().isEmpty
        ? 'Aspirant'
        : widget.studentName.trim();

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 74),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _theme.bg,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _theme.rim, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _a(Colors.black, 0.24),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Soft volumetric spotlight overlay
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.64, 0.0),
                      radius: 0.9,
                      colors: [_theme.spot, Colors.transparent],
                    ),
                  ),
                ),
              ),
            ),

            // Live 60fps Festival-Specific Particle Canvas
            if (!reduce)
              Positioned.fill(
                child: IgnorePointer(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final sz = Size(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      _ensureParticles(sz);
                      return AnimatedBuilder(
                        animation: _ctrl,
                        builder: (_, __) => CustomPaint(
                          size: sz,
                          painter: _FestParticlePainter(
                            fx: _theme.fx,
                            particles: _particles,
                            frame: _frame,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

            // Main Content Row: 3D Medallion + Full-Width Text Column
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 3D Levitating Medallion
                  SizedBox(
                    width: 44,
                    height: 48,
                    child: reduce
                        ? _buildMedallion(0.0)
                        : AnimatedBuilder(
                            animation: _ctrl,
                            builder: (_, __) => _buildMedallion(_ctrl.value),
                          ),
                  ),
                  const SizedBox(width: 10),

                  // Full-Width Text Column (Zero Truncation!)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Top Row: Badge on left + compact ID Card on right
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _a(Colors.white, 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _a(Colors.white, 0.28),
                                  ),
                                ),
                                child: Text(
                                  _theme.tag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFFFE875),
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: widget.onOpenIdCard,
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _a(Colors.white, 0.18),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: _a(Colors.white, 0.42),
                                    ),
                                  ),
                                  child: const Text(
                                    '🪪 ID Card',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),

                        // Full-Width Wish + Gold-Highlighted Student Name
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${_theme.wish}, ',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text: '$name!',
                                style: const TextStyle(
                                  color: Color(0xFFFFE875),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.22,
                            shadows: [
                              Shadow(
                                color: Color(0x73000000),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 2),

                        // Full-Width Bilingual Subtitle
                        Text(
                          _theme.sub,
                          style: TextStyle(
                            color: _a(Colors.white, 0.92),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            height: 1.32,
                            shadows: const [
                              Shadow(
                                color: Color(0x66000000),
                                blurRadius: 5,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Tricolour Ribbon on National Days
            if (_theme.tricolor)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 3,
                child: Row(
                  children: const [
                    Expanded(child: ColoredBox(color: Color(0xFFFF9933))),
                    Expanded(child: ColoredBox(color: Color(0xFFFFFFFF))),
                    Expanded(child: ColoredBox(color: Color(0xFF138808))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMedallion(double t) {
    final wave = math.sin(t * math.pi * 2);
    final dy = -2.5 * (wave + 1) * 0.5;
    final rotY = wave * 0.26;
    final rotX = -wave * 0.11;
    final shScale = 1.0 - 0.22 * (wave + 1) * 0.5;
    final shOpacity = 0.68 - 0.30 * (wave + 1) * 0.5;

    final mat = Matrix4.identity()
      ..setEntry(3, 2, 0.002)
      ..rotateY(rotY)
      ..rotateX(rotX);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Transform.translate(
          offset: Offset(0, dy),
          child: Transform(
            alignment: Alignment.center,
            transform: mat,
            child: Container(
              width: 39,
              height: 39,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.35, -0.45),
                  radius: 0.85,
                  colors: _theme.medalBg,
                ),
                border: Border.all(color: _a(Colors.white, 0.68), width: 1.8),
                boxShadow: [
                  BoxShadow(
                    color: _theme.medalGlow,
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Text(
                _theme.ico,
                style: const TextStyle(fontSize: 19, height: 1),
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Transform.scale(
          scale: shScale,
          child: Container(
            width: 22,
            height: 4.5,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: _a(Colors.black, shOpacity * 0.6),
            ),
          ),
        ),
      ],
    );
  }
}

class _Particle {
  double x, y, px, py, vx, vy, r, maxR, grow, w, h, rot, vrot, flip, vflip;
  double phase, alpha;
  bool flag;
  int life, maxLife;
  Color col;

  _Particle({
    required this.x,
    required this.y,
    this.px = 0,
    this.py = 0,
    required this.vx,
    required this.vy,
    this.r = 2,
    this.maxR = 16,
    this.grow = 0.16,
    this.w = 6,
    this.h = 3,
    this.rot = 0,
    this.vrot = 0,
    this.flip = 0,
    this.vflip = 0,
    this.phase = 0,
    this.alpha = 0.7,
    this.flag = false,
    this.life = 50,
    this.maxLife = 50,
    required this.col,
  });
}

class _FestParticlePainter extends CustomPainter {
  final _FestFx fx;
  final List<_Particle> particles;
  final int frame;

  const _FestParticlePainter({
    required this.fx,
    required this.particles,
    required this.frame,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = true;

    if (fx == _FestFx.fireworks) {
      for (final p in particles) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..color = _a(p.col, p.alpha);
        canvas.drawLine(Offset(p.px, p.py), Offset(p.x, p.y), paint);
        paint
          ..style = PaintingStyle.fill
          ..color = _a(Colors.white, p.alpha);
        canvas.drawCircle(Offset(p.x, p.y), 1.1, paint);
      }
      return;
    }

    for (final p in particles) {
      switch (fx) {
        case _FestFx.snow:
          if (p.flag) {
            _drawSnowflake(canvas, p.x, p.y, p.r, p.rot, p.alpha);
          } else {
            paint
              ..style = PaintingStyle.fill
              ..color = _a(p.col, p.alpha);
            canvas.drawCircle(Offset(p.x, p.y), p.r * 0.35, paint);
          }
        case _FestFx.flames:
          final flick = 0.72 + math.sin(frame * 0.2 + p.phase) * 0.28;
          paint
            ..style = PaintingStyle.fill
            ..color = _a(p.col, p.alpha * flick);
          if (p.flag) {
            _drawStar4(canvas, p.x, p.y, p.r * 1.1, paint);
          } else {
            _drawFlame(canvas, p.x, p.y, p.r, paint);
          }
        case _FestFx.tricolor:
          canvas.save();
          canvas.translate(p.x, p.y);
          canvas.rotate(p.rot);
          canvas.scale(math.cos(p.flip), 1.0);
          paint
            ..style = PaintingStyle.fill
            ..color = _a(p.col, p.alpha);
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: p.w, height: p.h),
            paint,
          );
          canvas.restore();
        case _FestFx.gulal:
          final prog = (p.r / p.maxR).clamp(0.0, 1.0);
          final rect = Rect.fromCircle(center: Offset(p.x, p.y), radius: p.r);
          paint
            ..style = PaintingStyle.fill
            ..shader = RadialGradient(
              colors: [_a(p.col, (1 - prog) * 0.42), _a(p.col, 0.0)],
            ).createShader(rect);
          canvas.drawCircle(Offset(p.x, p.y), p.r, paint);
          paint.shader = null;
        case _FestFx.crescent:
          final tw = 0.65 + math.sin(frame * 0.08 + p.phase) * 0.35;
          paint
            ..style = PaintingStyle.fill
            ..color = _a(p.col, p.alpha * tw);
          if (p.flag) {
            _drawCrescent(canvas, p.x, p.y, p.r, p.rot, paint);
          } else {
            _drawStar4(canvas, p.x, p.y, p.r * 0.85, paint);
          }
        case _FestFx.petals:
          paint
            ..style = PaintingStyle.fill
            ..color = _a(p.col, p.alpha);
          _drawPetal(canvas, p.x, p.y, p.r, p.rot, paint);
        case _FestFx.focus:
        case _FestFx.fireworks:
          final tw = 0.45 + math.sin(frame * 0.05 + p.phase) * 0.45;
          paint
            ..style = PaintingStyle.fill
            ..color = _a(p.col, p.alpha * tw);
          _drawStar4(canvas, p.x, p.y, p.r, paint);
      }
    }
  }

  void _drawStar4(Canvas canvas, double x, double y, double r, Paint paint) {
    final path = Path();
    for (int i = 0; i < 8; i++) {
      final rad = i.isEven ? r : r * 0.28;
      final a = (i * math.pi) / 4;
      final px = x + math.cos(a) * rad;
      final py = y + math.sin(a) * rad;
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawSnowflake(
    Canvas canvas,
    double x,
    double y,
    double r,
    double rot,
    double alpha,
  ) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(rot);
    final p = Paint()
      ..color = _a(Colors.white, alpha)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (int i = 0; i < 6; i++) {
      canvas.rotate(math.pi / 3);
      canvas.drawLine(Offset.zero, Offset(0, -r), p);
      canvas.drawLine(Offset(0, -r * 0.55), Offset(r * 0.25, -r * 0.78), p);
      canvas.drawLine(Offset(0, -r * 0.55), Offset(-r * 0.25, -r * 0.78), p);
    }
    canvas.restore();
  }

  void _drawFlame(Canvas canvas, double x, double y, double r, Paint paint) {
    final path = Path()
      ..moveTo(x, y - r * 1.45)
      ..cubicTo(
        x + r * 0.9,
        y - r * 0.2,
        x + r * 0.75,
        y + r * 0.95,
        x,
        y + r,
      )
      ..cubicTo(
        x - r * 0.75,
        y + r * 0.95,
        x - r * 0.9,
        y - r * 0.2,
        x,
        y - r * 1.45,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawCrescent(
    Canvas canvas,
    double x,
    double y,
    double r,
    double rot,
    Paint paint,
  ) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(rot);
    final outer = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    final inner = Path()
      ..addOval(Rect.fromCircle(center: Offset(r * 0.38, 0), radius: r * 0.76));
    final crescent = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(crescent, paint);
    canvas.restore();
  }

  void _drawPetal(
    Canvas canvas,
    double x,
    double y,
    double r,
    double rot,
    Paint paint,
  ) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(rot);
    final path = Path()
      ..moveTo(0, -r)
      ..cubicTo(r * 0.85, -r * 0.45, r * 0.7, r * 0.75, 0, r)
      ..cubicTo(-r * 0.7, r * 0.75, -r * 0.85, -r * 0.45, 0, -r)
      ..close();
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FestParticlePainter oldDelegate) =>
      oldDelegate.frame != frame || oldDelegate.fx != fx;
}
