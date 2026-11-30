import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/bookmark_store.dart';
import '../services/mock_rank_service.dart';
import '../services/notes_store.dart';
import '../services/revision_store.dart';
import '../services/study_store.dart';
import 'mock_test_attempt_screen.dart';
import '../widgets/di_image.dart';
import '../widgets/math_text.dart';
import '../widgets/score_share.dart';
import 'mock_leaderboard_screen.dart';

import '../app_colors.dart';

/// Result: marks (negative marking ke saath), accuracy, rank, sahi/galat/
/// unattempted aur har question ka explanation.
class MockTestScorecardScreen extends StatefulWidget {
  final MockTestModel test;
  final List<int?> answers;
  final int timeTakenSec;
  final bool autoSubmitted; // time khatam hone par khud submit hua
  final String? note; // e.g. "you are offline"

  /// Smart Revision ka topic-wise Mock (null = normal mock test). Revision mode me
  /// result sirf phone me jaata hai: revision schedule + Progress analysis. Rank /
  /// leaderboard / Mistake Notebook ki entries nahi badalti.
  final List<SavedQuestion>? revisionItems;
  final List<int>? questionTimesSec;

  const MockTestScorecardScreen({
    super.key,
    required this.test,
    required this.answers,
    this.timeTakenSec = 0,
    this.autoSubmitted = false,
    this.note,
    this.revisionItems,
    this.questionTimesSec,
  });

  @override
  State<MockTestScorecardScreen> createState() => _MockTestScorecardScreenState();
}

class _MockTestScorecardScreenState extends State<MockTestScorecardScreen> {
  late final MockResult _r;
  Future<MockRankInfo?>? _rankFuture; // revision mode me null
  late final bool _hasHindi;
  bool _hindi = false;
  Set<String> _saved = <String>{}; // ⭐ saved questions ki keys
  double? _prevAvgPct;
  double _targetCutPct = 70;

  Future<void> _loadPrevStatsAndCutoff() async {
    try {
      final hist = await StudyStore.history();
      final valid = hist.where((x) => x.maxMarks > 0).toList();
      final p = await SharedPreferences.getInstance();
      final cut = (p.getDouble('ysh_target_cut') ?? 70).clamp(35.0, 95.0).toDouble();
      if (!mounted) return;
      setState(() {
        _targetCutPct = cut;
        if (valid.isNotEmpty) {
          _prevAvgPct = valid.fold<double>(0, (s, x) => s + (x.marks / x.maxMarks * 100.0)) / valid.length;
        }
      });
    } catch (_) {}
  }

  Future<void> _saveToNotes(MockQuestion q) async {
    final text = mockText(q, _hindi);
    final opts = mockOptions(q, _hindi);
    final ansLetter = (q.correctIndex >= 0 && q.correctIndex < 26) ? String.fromCharCode(65 + q.correctIndex) : '';
    final ansText = (q.correctIndex >= 0 && q.correctIndex < opts.length) ? opts[q.correctIndex] : '';
    final exp = mockExplanation(q, _hindi).trim();
    final body = 'Q: $text\n\nAns: $ansLetter) $ansText'
        '${exp.isNotEmpty ? '\n\nExplanation: $exp' : ''}'
        '\n\nSource: ${widget.test.title}';
    final ok = await NotesStore.save(NoteItem(
      id: NotesStore.newId(),
      title: text.length > 72 ? text.substring(0, 72) : text,
      body: body,
      pinned: false,
      updatedMs: DateTime.now().millisecondsSinceEpoch,
    ));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(ok ? '📝 Saved to My Notes ✅' : 'Notes limit (200) poori ho gayi.'),
        duration: const Duration(seconds: 2),
      ));
  }

  void _reattemptWrong() {
    final wrongQs = <MockQuestion>[];
    for (var i = 0; i < widget.test.questions.length; i++) {
      final a = i < widget.answers.length ? widget.answers[i] : null;
      if (a != null && a != widget.test.questions[i].correctIndex) {
        wrongQs.add(widget.test.questions[i]);
      }
    }
    if (wrongQs.isEmpty) return;
    final retryTest = MockTestModel(
      id: '',
      folderId: '',
      title: 'Wrong Qs · ${widget.test.title}',
      questions: wrongQs,
      durationMinutes: wrongQs.length < 5 ? 5 : wrongQs.length,
      marksPerQuestion: 1,
      negativeMarks: 0,
      subject: widget.test.subject,
    );
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => MockTestAttemptScreen(test: retryTest),
    ));
  }

  Future<void> _loadSaved() async {
    try {
      final k = await BookmarkStore.keys();
      if (mounted) setState(() => _saved = k);
    } catch (_) {
      // star khali dikhega, review chalta rahega
    }
  }

  Future<void> _toggleSave(MockQuestion q) async {
    final k = BookmarkStore.keyOf(q);
    try {
      final r = await BookmarkStore.toggle(q, source: widget.test.title);
      if (!mounted) return;
      setState(() {
        if (r == BookmarkResult.saved) {
          _saved = {..._saved, k};
        } else if (r == BookmarkResult.removed) {
          _saved = _saved.where((e) => e != k).toSet();
        }
      });
      final msg = r == BookmarkResult.saved
          ? '⭐ Saved to Saved Questions / सेव हो गया'
          : r == BookmarkResult.removed
              ? 'Removed from Saved Questions / हटा दिया'
              : 'Saved Questions is full (300). Remove some first. / सीमा पूरी (300)।';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
    } catch (_) {
      // save na ho paye to bhi review nahi rukna chahiye
    }
  }

  @override
  void initState() {
    super.initState();
    _loadSaved();
    _loadPrevStatsAndCutoff();
    _r = MockResult.compute(widget.test, widget.answers);
    final rev = widget.revisionItems;
    if (rev != null) {
      // Revision Mock: schedule update + Progress history (galat sawal dobara notebook me nahi jaate).
      RevisionStore.recordSession(items: rev, answers: widget.answers, scheduled: true, respectSchedule: true)
          .whenComplete(() => RevisionStore.markMockDone(rev)); // diya hua Mock list se hat jaye
      StudyStore.recordRevisionMock(topic: widget.test.subject, result: _r);
    } else {
      // Study data (sirf phone me): history, galat sawal -> Mistake Notebook, daily goal.
      StudyStore.recordMockResult(test: widget.test, answers: widget.answers, result: _r);
    }
    _hasHindi = mockHasHindi(widget.test);
    // Rank ka kaam alag chalta hai - result turant dikhta hai, rank baad me aata hai.
    // Revision Mock me koi rank nahi (ye apni hi galtiyon ka practice hai).
    if (rev == null) {
      _rankFuture = MockRankService().submitAndGetRank(
        testId: widget.test.id,
        marks: _r.marks,
        timeSec: widget.timeTakenSec,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.test;
    final plus = _r.correct * t.marksPerQuestion;
    final minus = _r.wrong * t.negativeMarks;
    return Scaffold(
      appBar: AppBar(title: const Text('Result'), automaticallyImplyLeading: false),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFFFFF66), Color(0xFFFFFF29)]),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(t.title, textAlign: TextAlign.center, style: const TextStyle(color: AppC.onGold, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 10),
                Text('${fmtMarks(_r.marks)} / ${fmtMarks(_r.maxMarks)}', style: const TextStyle(color: AppC.onGold, fontWeight: FontWeight.bold, fontSize: 32)),
                const Text('Marks', style: TextStyle(color: AppC.onGold, fontSize: 13)),
                if (t.negativeMarks > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    '+${fmtMarks(plus)}  \u2212${fmtMarks(minus)} (negative)',
                    style: const TextStyle(color: AppC.onGold, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          if (widget.autoSubmitted) ...[
            const SizedBox(height: 10),
            Text('Time is up \u2014 your test was submitted automatically.',
                style: TextStyle(color: AppC.orange, fontSize: 12), textAlign: TextAlign.center),
          ],
          if (widget.note != null) ...[
            const SizedBox(height: 10),
            Text(widget.note!, style: TextStyle(color: AppC.orange, fontSize: 12), textAlign: TextAlign.center),
          ],
          const SizedBox(height: 14),
          Row(children: [
            if (widget.revisionItems == null)
              _rankTile()
            else
              _tile('Marks', '${fmtMarks(_r.marks)} / ${fmtMarks(_r.maxMarks)}', AppC.accent),
            const SizedBox(width: 8),
            _tile('Accuracy', '${_r.accuracy.toStringAsFixed(1)}%', AppC.text),
            const SizedBox(width: 8),
            _tile('Time', fmtDuration(widget.timeTakenSec), AppC.text),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            _tile('Correct', '${_r.correct}', AppC.green),
            const SizedBox(width: 8),
            _tile('Wrong', '${_r.wrong}', AppC.red),
            const SizedBox(width: 8),
            _tile('Unattempted', '${_r.unattempted}', AppC.muted),
          ]),
          if (widget.revisionItems == null)
            _rankNote()
          else
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Revision Mock: right answers move up your revision steps, wrong ones come back tomorrow.\nरिवीज़न मॉक: सही जवाब अगले स्टेप पर जाते हैं, गलत कल फिर आएँगे।',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppC.muted, fontSize: 11, height: 1.35),
              ),
            ),
          _comparisonBadge(),
          _cutoffMeterCard(),
          _timeAnalysisCard(),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _shareScore,
            icon: const Icon(Icons.share),
            label: const Text('Share Score Card / स्कोर कार्ड शेयर करें'),
          ),
          if (_r.wrong > 0) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _reattemptWrong,
              icon: const Icon(Icons.replay),
              label: Text('🔁 Re-attempt Wrong (${_r.wrong}) / गलत सवाल फिर करें'),
            ),
          ],
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: Text('Review', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15))),
            if (_hasHindi)
              Container(
                decoration: BoxDecoration(border: Border.all(color: AppC.text24), borderRadius: BorderRadius.circular(8)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  _langBtn('EN', !_hindi, () => setState(() => _hindi = false)),
                  _langBtn('\u0939\u093f\u0902', _hindi, () => setState(() => _hindi = true)),
                ]),
              ),
          ]),
          const SizedBox(height: 8),
          for (var i = 0; i < t.questions.length; i++) _reviewCard(i),
          const SizedBox(height: 10),
          if (widget.revisionItems == null) ...[
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => MockLeaderboardScreen(testId: t.id, testTitle: t.title, refreshOnOpen: true),
              )),
              icon: const Text('\u{1F3C6}', style: TextStyle(fontSize: 18)),
              label: const Text('Leaderboard'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppC.accent,
                side: BorderSide(color: AppC.accent),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (widget.revisionItems == null)
            ElevatedButton(onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst), child: const Text('Back to Home'))
          else
            ElevatedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Back to Smart Revision / वापस रिवीज़न')),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  void _shareScore() {
    ScoreShare.open(
      context,
      ScoreShareData(
        title: widget.test.title,
        big: '${fmtMarks(_r.marks)} / ${fmtMarks(_r.maxMarks)}',
        bigLabel: 'Marks',
        stats: [
          ['Accuracy', '${_r.accuracy.toStringAsFixed(1)}%'],
          ['Correct', '${_r.correct}'],
          ['Wrong', '${_r.wrong}'],
        ],
      ),
      rank: _rankFuture,
    );
  }

  Widget _comparisonBadge() {
    final prev = _prevAvgPct;
    if (prev == null || _r.maxMarks <= 0) return const SizedBox.shrink();
    final curPct = (_r.marks / _r.maxMarks * 100.0);
    final diff = curPct - prev;
    final better = diff >= 0;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: better ? AppC.greenWash : AppC.goldWash,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: better ? AppC.green : AppC.gold),
      ),
      child: Column(
        children: [
          Text(
            better
                ? '📈 +${diff.toStringAsFixed(1)}% better than your average'
                : '📉 ${diff.abs().toStringAsFixed(1)}% below your average',
            style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            'This test: ${curPct.toStringAsFixed(1)}%  •  Previous avg: ${prev.toStringAsFixed(1)}%',
            style: TextStyle(color: AppC.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _cutoffMeterCard() {
    if (_r.maxMarks <= 0) return const SizedBox.shrink();
    final cutMarks = _r.maxMarks * _targetCutPct / 100.0;
    final diff = _r.marks - cutMarks;
    final ok = diff >= 0;
    final frac = (_r.marks / _r.maxMarks).clamp(0.0, 1.0).toDouble();
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppC.card2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('🏆 Target Cutoff (${_targetCutPct.round()}%)', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13)),
              const Spacer(),
              Text('${fmtMarks(cutMarks)} / ${fmtMarks(_r.maxMarks)}', style: TextStyle(color: AppC.muted, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 8,
              backgroundColor: AppC.card,
              color: ok ? AppC.green : AppC.accent,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            ok
                ? '✅ +${fmtMarks(diff)} marks above cutoff! / कटऑफ पार!'
                : '🎯 ${fmtMarks(diff.abs())} marks needed to clear ${_targetCutPct.round()}% cutoff',
            style: TextStyle(color: ok ? AppC.green : AppC.red, fontWeight: FontWeight.bold, fontSize: 12.5),
          ),
          Slider(
            value: _targetCutPct,
            min: 35,
            max: 95,
            divisions: 12,
            label: '${_targetCutPct.round()}%',
            onChanged: (v) async {
              setState(() => _targetCutPct = v);
              try {
                final p = await SharedPreferences.getInstance();
                await p.setDouble('ysh_target_cut', v);
              } catch (_) {}
            },
          ),
        ],
      ),
    );
  }

  Widget _timeAnalysisCard() {
    final qt = widget.questionTimesSec;
    if (qt == null || qt.length != widget.test.questions.length) return const SizedBox.shrink();
    final rows = <_QTimeRow>[];
    for (var i = 0; i < widget.test.questions.length; i++) {
      final a = i < widget.answers.length ? widget.answers[i] : null;
      final t = qt[i];
      if (a != null || t > 0) {
        rows.add(_QTimeRow(i + 1, t, a, a != null && a == widget.test.questions[i].correctIndex));
      }
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    final att = rows.where((r) => r.ans != null).toList();
    final cor = att.where((r) => r.ok).toList();
    final wrg = att.where((r) => !r.ok).toList();
    int avgOf(List<_QTimeRow> list) => list.isEmpty ? 0 : (list.fold<int>(0, (s, r) => s + r.sec) / list.length).round();
    final slowest = List<_QTimeRow>.from(rows)..sort((a, b) => b.sec.compareTo(a.sec));
    final top3 = slowest.take(3).toList();
    final tip = wrg.isNotEmpty && cor.isNotEmpty
        ? (avgOf(wrg) > avgOf(cor)
            ? 'Galat sawalon par zyada time laga — atke sawal chhodkar aage badhein. / अटके सवाल छोड़कर आगे बढ़ें।'
            : 'Galat sawal jaldi mein hue — thoda ruk kar padhein. / थोड़ा रुककर पढ़ें।')
        : '';
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppC.card2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('⏱ Time analysis / समय विश्लेषण', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13.5)),
          const SizedBox(height: 6),
          Text(
            'Avg/question: ${avgOf(att)}s  •  Correct: ${avgOf(cor)}s  •  Wrong: ${avgOf(wrg)}s',
            style: TextStyle(color: AppC.text70, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'Slowest: ${top3.map((r) => 'Q${r.num} ${r.sec}s ${r.ans == null ? '⏭' : (r.ok ? '✅' : '❌')}').join('  ·  ')}',
            style: TextStyle(color: AppC.text, fontSize: 12.5),
          ),
          if (tip.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(tip, style: TextStyle(color: AppC.muted, fontSize: 11.5, height: 1.35)),
          ],
        ],
      ),
    );
  }

  Widget _tile(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(color: AppC.card2, borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18))),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: TextStyle(color: AppC.muted, fontSize: 11))),
        ]),
      ),
    );
  }

  Widget _rankTile() {
    return FutureBuilder<MockRankInfo?>(
      future: _rankFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              decoration: BoxDecoration(color: AppC.card2, borderRadius: BorderRadius.circular(12)),
              child: Column(children: [
                SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(height: 6),
                Text('Rank', style: TextStyle(color: AppC.muted, fontSize: 11)),
              ]),
            ),
          );
        }
        final info = snap.data;
        return _tile('Rank', info == null ? '\u2014' : '#${info.rank} / ${info.total}', AppC.accent);
      },
    );
  }

  Widget _rankNote() {
    if (_rankFuture == null) return const SizedBox.shrink();
    return FutureBuilder<MockRankInfo?>(
      future: _rankFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SizedBox.shrink();
        final info = snap.data;
        String? text;
        if (info == null) {
          text = 'Rank is not available right now (check your internet).';
        } else if (!info.firstAttempt) {
          text = 'Retake: your rank is based on your first attempt (${fmtMarks(info.countedMarks)} marks).';
        }
        if (text == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppC.muted, fontSize: 11)),
        );
      },
    );
  }

  Widget _langBtn(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: active ? AppC.gold : Colors.transparent, borderRadius: BorderRadius.circular(7)),
        child: Text(label, style: TextStyle(color: active ? AppC.onGold : AppC.text70, fontWeight: FontWeight.bold, fontSize: 13)),
      ),
    );
  }

  Widget _reviewCard(int i) {
    final q = widget.test.questions[i];
    final given = i < widget.answers.length ? widget.answers[i] : null;
    final correct = q.correctIndex;
    final opts = mockOptions(q, _hindi);
    final explanation = mockExplanation(q, _hindi).trim();
    // Reasoning directions: shown once, on the first question of a group.
    final passage = mockPassage(q, _hindi);
    final passageImg = q.passageImage.trim();
    final samePassageAsPrev = i > 0 &&
        mockPassage(widget.test.questions[i - 1], _hindi) == passage &&
        widget.test.questions[i - 1].passageImage.trim() == passageImg;

    final IconData icon;
    final Color iconColor;
    if (given == null) {
      icon = Icons.remove_circle_outline;
      iconColor = AppC.muted;
    } else if (given == correct) {
      icon = Icons.check_circle;
      iconColor = AppC.green;
    } else {
      icon = Icons.cancel;
      iconColor = AppC.red;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppC.card2, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((passage.isNotEmpty || passageImg.isNotEmpty) && !samePassageAsPrev)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppC.text12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (passage.isNotEmpty) MathText(passage, style: TextStyle(color: AppC.text70, fontSize: 12.5, height: 1.4)),
                  if (passageImg.isNotEmpty) Padding(padding: EdgeInsets.only(top: passage.isNotEmpty ? 8 : 0), child: DiImage(url: passageImg)),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: MathText('${i + 1}. ${mockText(q, _hindi)}', style: TextStyle(color: AppC.text, fontSize: 14, height: 1.35)),
              ),
              InkWell(
                onTap: () => _toggleSave(q),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 2, 4),
                  child: Icon(
                    _saved.contains(BookmarkStore.keyOf(q)) ? Icons.star : Icons.star_border,
                    color: _saved.contains(BookmarkStore.keyOf(q)) ? AppC.amber : AppC.text54,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var oi = 0; oi < opts.length; oi++) _reviewOption(oi, opts[oi], correct, given),
          if (given == null) Padding(padding: EdgeInsets.only(top: 4), child: Text('Not attempted', style: TextStyle(color: AppC.muted, fontSize: 12))),
          if (explanation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppC.goldWash, borderRadius: BorderRadius.circular(10)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Explanation', style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 4),
                  MathText(explanation, style: TextStyle(color: AppC.text, fontSize: 13, height: 1.35)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _saveToNotes(q),
              icon: const Icon(Icons.note_add_outlined, size: 16),
              label: const Text('Save to My Notes', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewOption(int oi, String text, int correct, int? given) {
    final isCorrect = oi == correct;
    final isGiven = oi == given;
    Color border = AppC.text12;
    Color textColor = AppC.text70;
    String mark = '';
    if (isCorrect) {
      border = AppC.green;
      textColor = AppC.green;
      mark = '  \u2713';
    } else if (isGiven) {
      border = AppC.red;
      textColor = AppC.red;
      mark = '  \u2717';
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: border)),
      child: MathText('${String.fromCharCode(65 + oi)}. $text$mark${isGiven ? '  (your answer)' : ''}',
          style: TextStyle(color: textColor, fontSize: 13)),
    );
  }
}

class _QTimeRow {
  final int num;
  final int sec;
  final int? ans;
  final bool ok;
  const _QTimeRow(this.num, this.sec, this.ans, this.ok);
}
