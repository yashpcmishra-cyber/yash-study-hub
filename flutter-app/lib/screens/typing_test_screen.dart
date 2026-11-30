import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';
import '../services/xp_store.dart';

/// Typing Speed & Accuracy Test (English + Hindi, 1 / 3 / 5 min, live WPM & Accuracy).
/// Web YSH PRO `yTyping` ke bilkul barabar — 0 Firestore reads/writes.
class TypingTestScreen extends StatefulWidget {
  const TypingTestScreen({super.key});

  @override
  State<TypingTestScreen> createState() => _TypingTestScreenState();
}

class _TypingTestScreenState extends State<TypingTestScreen> {
  static const String _kBestPref = 'ysh_typing_best_wpm';

  static const List<String> _enPassages = <String>[
    'Staff Selection Commission conducts combined graduate level examinations every year across India to recruit candidates for central government ministries and departments with strong analytical speed and accuracy.',
    'The Reserve Bank of India regulates monetary policy and maintains price stability while supporting economic growth through repo rate decisions liquidity management and supervision of commercial banks.',
    'Indian Railways connects major cities and rural towns across the country providing affordable transport for millions of passengers daily while modernizing stations and freight corridors with digital systems.',
  ];

  static const List<String> _hiPassages = <String>[
    'भारत का संविधान विश्व का सबसे बड़ा लिखित संविधान है जो सभी नागरिकों को समानता स्वतंत्रता और न्याय का मौलिक अधिकार प्रदान करता है।',
    'नियमित अभ्यास और सही समय प्रबंधन से किसी भी प्रतियोगी परीक्षा में सफलता प्राप्त की जा सकती है इसलिए प्रतिदिन मॉक टेस्ट और रिवीज़न करना आवश्यक है।',
  ];

  final TextEditingController _ctrl = TextEditingController();
  String _lang = 'en';
  int _mins = 1;
  int _idx = 0;
  bool _running = false;
  bool _done = false;
  int _leftSec = 60;
  DateTime? _startedAt;
  Timer? _timer;
  int _bestWpm = 0;

  @override
  void initState() {
    super.initState();
    _loadBest();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _loadBest() async {
    try {
      final p = await SharedPreferences.getInstance();
      final b = p.getInt(_kBestPref) ?? 0;
      if (mounted) setState(() => _bestWpm = b);
    } catch (_) {}
  }

  String get _sourceText {
    final list = _lang == 'hi' ? _hiPassages : _enPassages;
    return list[_idx % list.length];
  }

  void _startTimer() {
    if (_running || _done) return;
    _running = true;
    _startedAt = DateTime.now();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 300), (_) {
      if (!mounted || !_running || _startedAt == null) return;
      final el = DateTime.now().difference(_startedAt!).inSeconds;
      final left = (_mins * 60 - el).clamp(0, _mins * 60).toInt();
      if (left <= 0) {
        _finish();
      } else if (left != _leftSec) {
        setState(() => _leftSec = left);
      }
    });
  }

  Future<void> _finish() async {
    _timer?.cancel();
    if (!mounted) return;
    final st = _calcStats();
    setState(() {
      _running = false;
      _done = true;
      _leftSec = 0;
      if (st.wpm > _bestWpm) _bestWpm = st.wpm;
    });
    try {
      final p = await SharedPreferences.getInstance();
      if (st.wpm > (p.getInt(_kBestPref) ?? 0)) {
        await p.setInt(_kBestPref, st.wpm);
      }
    } catch (_) {}
    if (st.wpm >= 25 && st.acc >= 85) {
      await XpStore.add(10);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('⌨️ Great typing: ${st.wpm} WPM! +10 XP')),
        );
      }
    }
  }

  void _reset({String? lang, int? mins, bool nextPassage = false}) {
    _timer?.cancel();
    setState(() {
      if (lang != null) _lang = lang;
      if (mins != null) _mins = mins;
      final list = _lang == 'hi' ? _hiPassages : _enPassages;
      _idx = nextPassage ? (_idx + 1) % list.length : _idx % list.length;
      _running = false;
      _done = false;
      _leftSec = _mins * 60;
      _startedAt = null;
      _ctrl.clear();
    });
  }

  _TypingStats _calcStats() {
    final srcWords = _sourceText.split(RegExp(r'\s+'));
    final raw = _ctrl.text.trim();
    final usrWords = raw.isEmpty ? const <String>[] : raw.split(RegExp(r'\s+'));
    int ok = 0;
    int bad = 0;
    for (var i = 0; i < usrWords.length && i < srcWords.length; i++) {
      if (usrWords[i] == srcWords[i]) {
        ok++;
      } else {
        bad++;
      }
    }
    final minsElapsed = _startedAt == null
        ? 0.0
        : (DateTime.now().difference(_startedAt!).inMilliseconds / 60000.0).clamp(1.0 / 60.0, 60.0).toDouble();
    final wpm = minsElapsed > 0 ? (ok / minsElapsed).round() : 0;
    final acc = usrWords.isNotEmpty ? (ok / usrWords.length * 100.0).round() : 100;
    return _TypingStats(ok: ok, bad: bad, wpm: wpm, acc: acc);
  }

  String _fmt(int sec) {
    final m = (sec ~/ 60).toString();
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final st = _calcStats();
    final srcWords = _sourceText.split(RegExp(r'\s+'));
    final usrWords = _ctrl.text.isEmpty ? const <String>[] : _ctrl.text.split(RegExp(r'\s+'));

    return Scaffold(
      appBar: AppBar(title: const Text('Typing Test / टाइपिंग टेस्ट')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chip('English', _lang == 'en', () => _reset(lang: 'en')),
                _chip('हिंदी', _lang == 'hi', () => _reset(lang: 'hi')),
                for (final m in const [1, 3, 5])
                  _chip('$m min', _mins == m, () => _reset(mins: m)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _fmt(_leftSec),
                      style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w800, fontSize: 22),
                    ),
                    const Spacer(),
                    Text('Best: $_bestWpm WPM', style: TextStyle(color: AppC.muted, fontWeight: FontWeight.w600, fontSize: 12.5)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'WPM: ${st.wpm}  •  Accuracy: ${st.acc}%  •  Correct: ${st.ok}  •  Errors: ${st.bad}',
                  style: TextStyle(color: AppC.text70, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppC.card2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppC.line),
                  ),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        for (var i = 0; i < srcWords.length; i++) ...[
                          TextSpan(
                            text: srcWords[i],
                            style: TextStyle(
                              fontSize: 15.5,
                              height: 1.6,
                              color: (i < usrWords.length - 1 || (_done && i < usrWords.length))
                                  ? (usrWords[i] == srcWords[i] ? AppC.green : AppC.red)
                                  : AppC.text,
                              fontWeight: (i < usrWords.length - 1 || (_done && i < usrWords.length))
                                  ? FontWeight.w700
                                  : FontWeight.normal,
                              backgroundColor: (i == usrWords.length - 1 && _ctrl.text.isNotEmpty && !_done)
                                  ? AppC.goldWash
                                  : null,
                              decoration: ((i < usrWords.length - 1 || (_done && i < usrWords.length)) && usrWords[i] != srcWords[i])
                                  ? TextDecoration.underline
                                  : null,
                            ),
                          ),
                          if (i < srcWords.length - 1) const TextSpan(text: ' '),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _ctrl,
                  enabled: !_done,
                  maxLines: 4,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: TextStyle(color: AppC.text, fontSize: 15),
                  decoration: const InputDecoration(
                    hintText: 'Start typing here… / यहाँ टाइप करना शुरू करें…',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    if (_done) return;
                    if (!_running && v.isNotEmpty) _startTimer();
                    if (v.length >= _sourceText.length) {
                      _finish();
                    } else {
                      setState(() {});
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton(onPressed: () => _reset(), child: const Text('↺ Restart')),
                    const SizedBox(width: 8),
                    OutlinedButton(onPressed: () => _reset(nextPassage: true), child: const Text('Next Passage →')),
                    if (_running) ...[
                      const SizedBox(width: 8),
                      ElevatedButton(onPressed: _finish, child: const Text('Finish')),
                    ],
                  ],
                ),
                if (_done) ...[
                  const SizedBox(height: 10),
                  Text(
                    '✅ Test Complete! Upar apna WPM aur Accuracy dekhein.',
                    style: TextStyle(color: AppC.green, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Typing speed & accuracy practice. OTG/Bluetooth keyboard par best chalta hai.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppC.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool on, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: on ? AppC.gold : AppC.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? AppC.accent : AppC.line),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: on ? AppC.onGold : AppC.text,
              fontWeight: on ? FontWeight.bold : FontWeight.normal,
              fontSize: 12.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _TypingStats {
  final int ok;
  final int bad;
  final int wpm;
  final int acc;
  const _TypingStats({required this.ok, required this.bad, required this.wpm, required this.acc});
}
