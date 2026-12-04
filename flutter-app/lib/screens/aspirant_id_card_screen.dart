import 'dart:io';
import 'dart:ui' as ui;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';
import '../services/aspirant_store.dart';
import '../services/auto_time_tracker.dart';
import '../services/badge_store.dart';
import '../services/firestore_service.dart';
import '../services/study_store.dart';
import '../services/syllabus_store.dart';
import '../services/xp_store.dart';

class _IdTheme {
  final String name;
  final Color bg1;
  final Color bg2;
  final Color accent;
  final Color sub;
  const _IdTheme(this.name, this.bg1, this.bg2, this.accent, this.sub);
}

/// Digital Aspirant ID & Complete Report Card (3 themes, PNG Share/Save,
/// Target Exam selector + manual exam input). Matches Web #/idcard.
class AspirantIdCardScreen extends StatefulWidget {
  const AspirantIdCardScreen({super.key});

  @override
  State<AspirantIdCardScreen> createState() => _AspirantIdCardScreenState();
}

class _AspirantIdCardScreenState extends State<AspirantIdCardScreen> {
  static const List<_IdTheme> _themes = <_IdTheme>[
    _IdTheme('Royal Navy Gold', Color(0xFF000066), Color(0xFF1D35A8), Color(0xFFFFE066), Color(0xFFCBD5FF)),
    _IdTheme('Obsidian Neon', Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF38BDF8), Color(0xFFBAE6FD)),
    _IdTheme('Emerald Elite', Color(0xFF064E3B), Color(0xFF0F766E), Color(0xFF6EE7B7), Color(0xFFCCFBF1)),
  ];

  final GlobalKey _cardKey = GlobalKey();
  final TextEditingController _manualCtrl = TextEditingController();

  int _themeIdx = 0;
  bool _loading = true;
  bool _busy = false;

  String _name = 'Yash Aspirant';
  String _dreamExam = '';
  String _code = '';
  String _joined = '';
  String _batchLabel = 'Free Learner';
  int _mocks = 0;
  int _qs = 0;
  int _avg = 0;
  int _acc = 0;
  int _pctile = 0;
  int _streak = 0;
  int _todayMin = 0;
  String _totalUsage = '0s';
  int _xpTotal = 0;
  int _level = 1;
  String _rank = 'Beginner';
  String _badges = '0/0';
  int _trophies = 0;
  String _strongest = '—';
  String _weakest = '—';
  int _sylPct = 0;
  String _sylLbl = 'Not set';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final nm = (prefs.getString('student_name') ?? '').trim();
      final dr = await AspirantStore.getDreamExam();
      final code = await AspirantStore.getOrCreateMemberCode();
      final joined = await AspirantStore.getOrCreateJoinedAt();
      final hist = await StudyStore.history();
      final xp = await XpStore.info();
      final sk = await StudyStore.readStreak();
      final totSec = await AutoTimeTracker.totalUsageSeconds();
      final todaySec = await AutoTimeTracker.todayUsageSeconds();
      final trophies = await AspirantStore.getTrophies();

      var sm = 0.0, sx = 0.0;
      var sc = 0, sw = 0;
      final subj = <String, List<int>>{};
      for (final h in hist) {
        sm += h.marks;
        sx += h.maxMarks;
        sc += h.correct;
        sw += h.wrong;
        final k = h.subject.trim().isEmpty ? 'General' : h.subject.trim();
        final cur = subj.putIfAbsent(k, () => <int>[0, 0]);
        cur[0] += h.correct;
        cur[1] += h.wrong;
      }
      final avg = sx > 0 ? (sm * 100 / sx).round() : 0;
      final acc = (sc + sw) > 0 ? (sc * 100 / (sc + sw)).round() : 0;
      final pctile = hist.isNotEmpty ? (avg * 0.72 + acc * 0.28).round().clamp(15, 99) : 0;

      final ranked = subj.entries
          .where((e) => (e.value[0] + e.value[1]) >= 1)
          .map((e) => MapEntry(e.key, (e.value[0] * 100 / (e.value[0] + e.value[1])).round()))
          .toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final strongest = ranked.isNotEmpty ? '${ranked.first.key} (${ranked.first.value}%)' : '—';
      final weakest = ranked.length >= 2 ? '${ranked.last.key} (${ranked.last.value}%)' : '—';

      var sylPct = 0;
      var sylLbl = 'Not set';
      try {
        final ex = await SyllabusStore.selectedExam();
        if (ex != null && ex.totalTopics > 0) {
          final done = SyllabusStore.doneCount(ex, await SyllabusStore.doneMap());
          sylPct = (done * 100 / ex.totalTopics).round();
          sylLbl = '$sylPct% ($done/${ex.totalTopics})';
        }
      } catch (_) {}

      var bdg = '0/0';
      try {
        final bl = await BadgeStore.evaluate();
        bdg = '${bl.where((b) => b.unlocked).length}/${bl.length}';
      } catch (_) {}

      var batchLabel = 'Free Learner';
      try {
        final email = FirebaseAuth.instance.currentUser?.email ?? '';
        if (email.isNotEmpty) {
          final fs = FirestoreService();
          final batches = await fs.streamBatches(cache: true).first.timeout(const Duration(seconds: 4));
          final paid = batches.where((b) => b.price > 0).toList();
          if (paid.isNotEmpty) {
            final granted = await fs.grantedBatchIds(email, paid.map((b) => b.id).toList());
            final titles = paid.where((b) => granted.contains(b.id)).map((b) => b.title).where((t) => t.isNotEmpty).toList();
            if (titles.isNotEmpty) batchLabel = titles.join(', ');
          }
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _name = nm.isEmpty ? 'Yash Aspirant' : nm;
        _dreamExam = dr;
        if (!kDreamExamList.contains(dr)) {
          _manualCtrl.text = dr;
        }
        _code = code;
        _joined = joined;
        _batchLabel = batchLabel;
        _mocks = hist.length;
        _qs = sc + sw;
        _avg = avg;
        _acc = acc;
        _pctile = pctile;
        _streak = sk.days;
        _todayMin = (todaySec / 60.0).round();
        _totalUsage = AutoTimeTracker.fmtUsage(totSec);
        _xpTotal = xp.total;
        _level = xp.level;
        _rank = xp.title.split(' / ').first;
        _badges = bdg;
        _trophies = trophies.length;
        _strongest = strongest;
        _weakest = weakest;
        _sylPct = sylPct;
        _sylLbl = sylLbl;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setDreamExam(String exam) async {
    final clean = exam.trim();
    if (clean.isEmpty) return;
    await AspirantStore.setDreamExam(clean);
    if (!mounted) return;
    setState(() {
      _dreamExam = clean;
      if (kDreamExamList.contains(clean)) _manualCtrl.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('🎯 Target Exam updated: $clean')),
    );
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
      final file = File('${dir.path}/aspirant_report_id_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'My Yash Study Hub Aspirant Report Card 🪪💪',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not export ID Card image.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final th = _themes[_themeIdx];
    final now = DateTime.now();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final dtStr = '${now.day} ${months[now.month - 1]} ${now.year}';
    final mastery = ((_avg * 0.5) + (_acc * 0.3) + (_sylPct * 0.2)).round().clamp(0, 100);
    final targetDisplay = _dreamExam.isEmpty ? 'Competitive Exams' : _dreamExam;
    final initial = _name.isNotEmpty ? _name[0].toUpperCase() : 'Y';

    return Scaffold(
      appBar: AppBar(title: const Text('🪪 Digital Aspirant ID Card')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: List<Widget>.generate(_themes.length, (i) {
                    return ChoiceChip(
                      label: Text(_themes[i].name),
                      selected: _themeIdx == i,
                      onSelected: (_) => setState(() => _themeIdx = i),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                RepaintBoundary(
                  key: _cardKey,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [th.bg1, th.bg2],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: th.accent, width: 2.2),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header Strip
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '🎓 YASH STUDY HUB',
                                      style: TextStyle(color: th.accent, fontWeight: FontWeight.w900, fontSize: 14),
                                    ),
                                    Text(
                                      'OFFICIAL ASPIRANT ID & REPORT CARD',
                                      style: TextStyle(color: th.sub, fontWeight: FontWeight.w700, fontSize: 9.5),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    _code,
                                    style: TextStyle(color: th.accent, fontWeight: FontWeight.bold, fontSize: 10.5, fontFamily: 'monospace'),
                                  ),
                                  Text(
                                    'Updated: $dtStr',
                                    style: TextStyle(color: th.sub, fontSize: 9.5),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Avatar & Identity
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: th.accent,
                              child: Text(
                                initial,
                                style: const TextStyle(color: Color(0xFF0B1240), fontWeight: FontWeight.w900, fontSize: 26),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '🎯 Target: $targetDisplay',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: th.accent, fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '🏅 $_rank (Level $_level) · Joined $_joined',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: th.sub, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Batch strip
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: '🎓 Batch:  ', style: TextStyle(color: th.accent, fontWeight: FontWeight.bold)),
                                TextSpan(text: _batchLabel, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // 6 KPI boxes
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 1.75,
                          children: [
                            _kpiBox(th, '📝 Mocks Attempted', '$_mocks Tests', '$_qs Qs solved'),
                            _kpiBox(th, '📊 Overall Accuracy', '$_acc%', _mocks > 0 ? 'Across all tests' : 'Attempt a test'),
                            _kpiBox(th, '📈 Avg Score & %ile', '$_avg%', _pctile > 0 ? 'Est. ${_pctile}th %ile' : '—'),
                            _kpiBox(th, '🔥 Study Streak', '$_streak Days', 'Keep going!'),
                            _kpiBox(th, '⏱️ Total Time Usage', _totalUsage, 'Today: $_todayMin min'),
                            _kpiBox(th, '⭐ XP & Awards', '$_xpTotal XP', 'Badges $_badges · 🏆 $_trophies'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Progress & Performance Summary
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '📊 PROGRESS & PERFORMANCE SUMMARY',
                                style: TextStyle(color: th.accent, fontWeight: FontWeight.w800, fontSize: 11.5),
                              ),
                              const SizedBox(height: 6),
                              Text('💪 Strongest Subject:  $_strongest', style: const TextStyle(color: Colors.white, fontSize: 12)),
                              const SizedBox(height: 3),
                              Text('🎯 Focus Area:  $_weakest', style: const TextStyle(color: Colors.white, fontSize: 12)),
                              const SizedBox(height: 3),
                              Text('📚 Syllabus Progress:  $_sylLbl', style: const TextStyle(color: Colors.white, fontSize: 12)),
                              const SizedBox(height: 8),
                              Text('Overall Readiness Score: $mastery%', style: TextStyle(color: th.sub, fontSize: 11)),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: (mastery / 100.0).clamp(0.04, 1.0),
                                  minHeight: 8,
                                  backgroundColor: Colors.white.withOpacity(0.18),
                                  valueColor: AlwaysStoppedAnimation<Color>(th.accent),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '✅ Verified Digital Aspirant Report Card · Yash Study Hub',
                          style: TextStyle(color: th.sub, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _busy ? null : _sharePng,
                  icon: const Icon(Icons.share),
                  label: Text(_busy ? 'Preparing PNG…' : 'Share / Save Report ID PNG'),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppC.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppC.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '🎯 Change Target / Dream Exam',
                        style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14.5),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: kDreamExamList.map((ex) {
                          return ChoiceChip(
                            label: Text(ex, style: const TextStyle(fontSize: 12)),
                            selected: _dreamExam == ex,
                            onSelected: (_) => _setDreamExam(ex),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _manualCtrl,
                              maxLength: 55,
                              style: TextStyle(color: AppC.text, fontSize: 13.5),
                              decoration: const InputDecoration(
                                counterText: '',
                                hintText: 'Manual exam name… (e.g. NDA, AFCAT)',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => _setDreamExam(_manualCtrl.text),
                            child: const Text('Set'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _kpiBox(_IdTheme th, String title, String value, String sub) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.11),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: th.sub, fontSize: 10.5)),
          const SizedBox(height: 3),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 2),
          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: th.accent, fontSize: 10.5)),
        ],
      ),
    );
  }
}
