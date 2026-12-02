import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../app_colors.dart';
import '../services/study_store.dart';
import '../services/study_time_store.dart';
import '../services/xp_store.dart';

/// Shareable Daily Study Card PNG generator using RepaintBoundary + existing share_plus/path_provider (0 DB calls).
class DailyStudyCardScreen extends StatefulWidget {
  const DailyStudyCardScreen({super.key});

  @override
  State<DailyStudyCardScreen> createState() => _DailyStudyCardScreenState();
}

class _DailyStudyCardScreenState extends State<DailyStudyCardScreen> {
  final GlobalKey _cardKey = GlobalKey();
  int _theme = 0;
  int _streak = 0;
  int _todayMins = 0;
  int _level = 1;
  int _xpTotal = 0;
  int _accPct = 0;
  int _tests = 0;
  bool _busy = false;

  static const List<List<Color>> _grads = [
    [Color(0xFF000066), Color(0xFF1A2B88)],
    [Color(0xFF064E3B), Color(0xFF0F766E)],
    [Color(0xFF451A03), Color(0xFF9A3412)],
  ];
  static const List<String> _names = ['Royal Navy', 'Emerald Night', 'Sunset Gold'];

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final st = await StudyStore.readStreak();
    final nowD = DateTime.now();
    final todayKey = '${nowD.year.toString().padLeft(4, '0')}-${nowD.month.toString().padLeft(2, '0')}-${nowD.day.toString().padLeft(2, '0')}';
    final mins = ((await StudyTimeStore.secondsOn(todayKey)) / 60.0).round();
    final xp = await XpStore.info();
    final hist = await StudyStore.history();
    var c = 0, w = 0;
    for (final h in hist) {
      c += h.correct;
      w += h.wrong;
    }
    if (!mounted) return;
    setState(() {
      _streak = st.days;
      _todayMins = mins;
      _level = xp.level;
      _xpTotal = xp.total;
      _tests = hist.length;
      _accPct = (c + w) == 0 ? 0 : (c * 100 / (c + w)).round();
    });
  }

  Future<void> _sharePng() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final boundary = _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/ysh_study_card_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      await Share.shareXFiles([XFile(file.path)], text: 'My Daily Study Progress — Yash Study Hub 💪');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not export card image.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dt = '${now.day}/${now.month}/${now.year}';
    final g = _grads[_theme];
    return Scaffold(
      appBar: AppBar(title: const Text('🖼️ Daily Study Card PNG')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            children: List.generate(3, (i) => ChoiceChip(
              label: Text(_names[i]),
              selected: _theme == i,
              onSelected: (_) => setState(() => _theme = i),
            )),
          ),
          const SizedBox(height: 12),
          RepaintBoundary(
            key: _cardKey,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: g, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('YASH STUDY HUB', style: TextStyle(color: Color(0xFFFFE066), fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 0.8)),
                  Text('Daily Study Progress Card · $dt', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 14),
                  Text('Level $_level · $_xpTotal XP', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 22)),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.7,
                    children: [
                      _statBox('🔥 Study Streak', '$_streak Days'),
                      _statBox('⏱️ Studied Today', '$_todayMins min'),
                      _statBox('📝 Tests Done', '$_tests'),
                      _statBox('📊 Accuracy', '$_accPct%'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('Consistency beats intensity. Keep going! 💪', style: TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _busy ? null : _sharePng,
            icon: const Icon(Icons.share),
            label: Text(_busy ? 'Preparing PNG…' : 'Share / Save Study Card PNG'),
          ),
        ],
      ),
    );
  }

  Widget _statBox(String label, String val) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.13), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
          const SizedBox(height: 4),
          Text(val, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        ],
      ),
    );
  }
}
