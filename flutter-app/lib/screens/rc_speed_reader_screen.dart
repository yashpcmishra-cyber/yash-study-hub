import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';

class _RcPassage {
  final String shortTab;
  final String title;
  final String body;
  const _RcPassage(this.shortTab, this.title, this.body);
}

/// RC Speed Reader (Reading Comprehension WPM Trainer).
/// 3 passages, optional live word-by-word Pacer (180–300 WPM), Best WPM saved locally.
/// Matches Web #/rcreader.
class RcSpeedReaderScreen extends StatefulWidget {
  const RcSpeedReaderScreen({super.key});

  @override
  State<RcSpeedReaderScreen> createState() => _RcSpeedReaderScreenState();
}

class _RcSpeedReaderScreenState extends State<RcSpeedReaderScreen> {
  static const String _kBestWpm = 'ysh_rc_best_wpm';

  static const List<_RcPassage> _passages = <_RcPassage>[
    _RcPassage(
      'Monetary',
      'Monetary Policy & Inflation',
      'Central banks across emerging economies face a delicate balancing act between containing retail inflation and sustaining credit growth. When food and energy prices surge due to erratic monsoons or supply bottlenecks, policymakers often hold repo rates steady to anchor inflation expectations. However, prolonged high borrowing costs can dampen private capital expenditure and slow small business expansion. Effective monetary transmission therefore depends not only on rate decisions, but also on clear forward guidance and liquidity management across the banking system.',
    ),
    _RcPassage(
      'Digital',
      'Digital Public Infrastructure',
      'India’s Unified Payments Interface has transformed everyday commerce by making instant bank-to-bank transfers nearly costless. Small street vendors, rural cooperatives, and urban enterprises alike now build verifiable digital transaction histories, which in turn unlock formal micro-credit. As interoperability expands across borders, strong cybersecurity standards, real-time fraud monitoring, and consumer grievance redressal remain essential pillars to preserve public trust in digital finance.',
    ),
    _RcPassage(
      'Green',
      'Green Hydrogen & Energy Shift',
      'Transitioning heavy industries such as steel, fertilizer, and refining away from fossil fuels requires clean alternatives that batteries alone cannot supply. Green hydrogen, produced by splitting water using renewable electricity, offers a promising decarbonization pathway. Scaling this ecosystem demands lower electrolyzer costs, dedicated transmission corridors, and predictable long-term off-take agreements that give domestic manufacturers the confidence to invest at scale.',
    ),
  ];

  int _idx = 0;
  int _targetWpm = 220; // 0 = Off
  int _startMs = 0;
  int _wpm = 0;
  int _bestWpm = 0;
  int _hlWord = -1;
  Timer? _pacerTimer;

  @override
  void initState() {
    super.initState();
    _loadBest();
  }

  @override
  void dispose() {
    _pacerTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadBest() async {
    try {
      final p = await SharedPreferences.getInstance();
      final b = p.getInt(_kBestWpm) ?? 0;
      if (mounted) setState(() => _bestWpm = b);
    } catch (_) {}
  }

  Future<void> _saveBest(int b) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_kBestWpm, b);
    } catch (_) {}
  }

  void _stopPacer() {
    _pacerTimer?.cancel();
    _pacerTimer = null;
    _hlWord = -1;
  }

  void _startReading() {
    _stopPacer();
    final words = _passages[_idx].body.split(RegExp(r'\s+'));
    setState(() {
      _startMs = DateTime.now().millisecondsSinceEpoch;
      _wpm = 0;
      _hlWord = _targetWpm > 0 ? 0 : -1;
    });
    if (_targetWpm > 0) {
      final ms = (60000 / _targetWpm).round().clamp(120, 1500);
      _pacerTimer = Timer.periodic(Duration(milliseconds: ms), (_) {
        if (!mounted) return;
        if (_hlWord + 1 >= words.length) {
          _finishReading();
          return;
        }
        setState(() => _hlWord++);
      });
    }
  }

  void _finishReading() {
    final words = _passages[_idx].body.split(RegExp(r'\s+')).length;
    final elapsedSec = ((DateTime.now().millisecondsSinceEpoch - (_startMs > 0 ? _startMs : DateTime.now().millisecondsSinceEpoch)) / 1000.0);
    final sec = elapsedSec < 2.0 ? 2.0 : elapsedSec;
    final measured = (words * 60.0 / sec).round();
    _stopPacer();
    setState(() {
      _wpm = measured;
      _startMs = 0;
      if (measured > _bestWpm) {
        _bestWpm = measured;
        _saveBest(_bestWpm);
      }
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('📖 Reading Speed: $measured WPM!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _passages[_idx];
    final words = p.body.split(RegExp(r'\s+'));
    final tier = _wpm >= 240
        ? '🔥 PO Topper Speed'
        : _wpm >= 160
            ? '✅ Exam Ready'
            : '📈 Keep Practicing';

    return Scaffold(
      appBar: AppBar(title: const Text('📖 RC Speed Reader')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: List<Widget>.generate(_passages.length, (i) {
              return ChoiceChip(
                label: Text(_passages[i].shortTab),
                selected: _idx == i,
                onSelected: (_) {
                  _stopPacer();
                  setState(() {
                    _idx = i;
                    _wpm = 0;
                    _startMs = 0;
                  });
                },
              );
            }),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Pacer:', style: TextStyle(color: AppC.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
              for (final v in const [0, 180, 220, 260, 300])
                ChoiceChip(
                  label: Text(v == 0 ? 'Off' : '$v WPM'),
                  selected: _targetWpm == v,
                  onSelected: (_) => setState(() => _targetWpm = v),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.title, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  '${words.length} words · Best: $_bestWpm WPM',
                  style: TextStyle(color: AppC.muted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                if (_hlWord >= 0)
                  RichText(
                    text: TextSpan(
                      style: TextStyle(color: AppC.text, fontSize: 15, height: 1.7),
                      children: List<InlineSpan>.generate(words.length, (i) {
                        final sp = i == words.length - 1 ? '' : ' ';
                        if (i == _hlWord) {
                          return TextSpan(
                            text: '${words[i]}$sp',
                            style: TextStyle(
                              backgroundColor: AppC.gold,
                              color: AppC.onGold,
                              fontWeight: FontWeight.bold,
                            ),
                          );
                        }
                        return TextSpan(text: '${words[i]}$sp');
                      }),
                    ),
                  )
                else
                  Text(p.body, style: TextStyle(color: AppC.text, fontSize: 15, height: 1.7)),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _startMs > 0 ? _finishReading : _startReading,
                    child: Text(_startMs > 0 ? '⏹ I Finished Reading' : '▶️ Start Reading Timer'),
                  ),
                ),
                if (_wpm > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppC.card2,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text('$_wpm WPM', style: TextStyle(color: AppC.accent, fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(tier, style: TextStyle(color: AppC.muted, fontSize: 12.5)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
