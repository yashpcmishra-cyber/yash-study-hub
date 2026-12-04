import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/bookmark_store.dart';
import '../services/mock_rank_service.dart';
import '../widgets/di_image.dart';
import '../widgets/score_share.dart';
import '../widgets/scratchpad_overlay.dart';

import '../app_colors.dart';

/// Ek-ek sawal ka quiz, har jawab ke turant baad sahi/galat + explanation.
/// Daily Quiz aur Smart Revision ki practice - dono isi screen se chalte hain.
/// Natija [onFinished] ko diya jaata hai (wahi goal / notebook update karta hai).
/// Is screen se Firestore ko kuch nahi chhua jaata.
class QuizSessionScreen extends StatefulWidget {
  final String title;
  final List<MockQuestion> questions;
  final Future<void> Function(List<int?> answers) onFinished;

  const QuizSessionScreen({
    super.key,
    required this.title,
    required this.questions,
    required this.onFinished,
  });

  @override
  State<QuizSessionScreen> createState() => _QuizSessionScreenState();
}

class _QuizSessionScreenState extends State<QuizSessionScreen> {
  int _i = 0;
  int? _picked;
  late final List<int?> _answers = List<int?>.filled(widget.questions.length, null);
  bool _hindi = false;
  bool _finishing = false;
  bool _done = false;
  Set<String> _saved = <String>{};
  final _scratch = ScratchpadController(); // ⭐ saved questions ki keys

  @override
  void dispose() {
    _scratch.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    try {
      final k = await BookmarkStore.keys();
      if (mounted) setState(() => _saved = k);
    } catch (_) {
      // star khali dikhega, quiz chalta rahega
    }
  }

  Future<void> _toggleSave() async {
    final q = _q;
    final k = BookmarkStore.keyOf(q);
    try {
      final r = await BookmarkStore.toggle(q, source: widget.title);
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
      // save na ho paye to bhi quiz nahi rukna chahiye
    }
  }

  bool get _hasHindi => widget.questions.any((q) => q.textHi.trim().isNotEmpty);
  MockQuestion get _q => widget.questions[_i];

  void _pick(int oi) {
    if (_picked != null) return;
    setState(() {
      _picked = oi;
      _answers[_i] = oi;
    });
  }

  Future<void> _next() async {
    if (_i < widget.questions.length - 1) {
      setState(() {
        _i++;
        _picked = null;
      });
      return;
    }
    setState(() => _finishing = true);
    try {
      await widget.onFinished(List<int?>.from(_answers));
    } catch (_) {
      // Natija save na bhi ho to student ko score dikhna chahiye.
    }
    if (mounted) setState(() {
      _finishing = false;
      _done = true;
    });
  }

  Future<bool> _confirmLeave() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppC.card2,
        title: Text('Leave the quiz? / क्विज़ बीच में छोड़ना है?', style: TextStyle(color: AppC.text, fontSize: 16)),
        content: Text('Your progress so far will not be saved. / अभी तक का प्रोग्रेस सेव नहीं होगा।', style: TextStyle(color: AppC.text70, fontSize: 13)),
        actions: [
            if (!_done)
              IconButton(
                tooltip: 'Rough Sheet / Scratchpad',
                icon: const Icon(Icons.draw_rounded),
                onPressed: () => _scratch.toggle(),
              ),
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Continue')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Exit', style: TextStyle(color: AppC.red))),
        ],
      ),
    );
    return r == true;
  }

  @override
  Widget build(BuildContext context) {
    final inProgress = !_done && (_i > 0 || _picked != null);
    return PopScope(
      canPop: !inProgress,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final leave = await _confirmLeave();
        if (leave && mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title, style: const TextStyle(fontSize: 16)),
          actions: [
            if (_hasHindi && !_done)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(8)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _langBtn('EN', !_hindi, () => setState(() => _hindi = false)),
                    _langBtn('हिं', _hindi, () => setState(() => _hindi = true)),
                  ]),
                ),
              ),
          ],
        ),
        body: _done
            ? _resultView()
            : Stack(
                children: [
                  _questionView(),
                  ScratchpadOverlay(controller: _scratch),
                ],
              ),
      ),
    );
  }

  Widget _langBtn(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: active ? AppC.gold : Colors.transparent, borderRadius: BorderRadius.circular(7)),
        child: Text(label, style: TextStyle(color: active ? AppC.onGold : Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
      ),
    );
  }

  Widget _questionView() {
    final q = _q;
    final total = widget.questions.length;
    final opts = mockOptions(q, _hindi);
    final passage = mockPassage(q, _hindi);
    final passageImg = q.passageImage.trim();
    final explanation = mockExplanation(q, _hindi).trim();
    final answered = _picked != null;
    final isSaved = _saved.contains(BookmarkStore.keyOf(q));

    return Column(
      children: [
        LinearProgressIndicator(value: (_i + (answered ? 1 : 0)) / total, minHeight: 4, backgroundColor: AppC.text12, color: AppC.accent),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(children: [
                Text('Question ${_i + 1} / $total', style: TextStyle(color: AppC.muted, fontSize: 12)),
                const Spacer(),
                IconButton(
                  tooltip: isSaved ? 'Remove from saved' : 'Save this question',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    isSaved ? Icons.star : Icons.star_border,
                    color: isSaved ? AppC.amber : AppC.text54,
                  ),
                  onPressed: _toggleSave,
                ),
              ]),
              if (passage.isNotEmpty || passageImg.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppC.text12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (passage.isNotEmpty) Text(passage, style: TextStyle(color: AppC.text70, fontSize: 12.5, height: 1.4)),
                      if (passageImg.isNotEmpty) Padding(padding: EdgeInsets.only(top: passage.isNotEmpty ? 8 : 0), child: DiImage(url: passageImg)),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppC.card2, borderRadius: BorderRadius.circular(14)),
                child: Text(mockText(q, _hindi), style: TextStyle(color: AppC.text, fontSize: 15.5, height: 1.4, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 12),
              for (var oi = 0; oi < opts.length; oi++) _option(oi, opts[oi], q.correctIndex),
              if (answered && explanation.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppC.goldWash, borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Explanation', style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(explanation, style: TextStyle(color: AppC.text, fontSize: 13, height: 1.35)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: (answered && !_finishing) ? _next : null,
              child: _finishing
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_i == total - 1 ? 'Finish' : 'Next'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _option(int oi, String text, int correct) {
    final answered = _picked != null;
    final isCorrect = oi == correct;
    final isPicked = oi == _picked;
    var border = AppC.text24;
    var fill = Colors.transparent;
    var textColor = AppC.text;
    var mark = '';
    if (answered && isCorrect) {
      border = AppC.green;
      fill = AppC.greenWash;
      textColor = AppC.green;
      mark = '  ✓';
    } else if (answered && isPicked) {
      border = AppC.red;
      fill = AppC.redWash;
      textColor = AppC.red;
      mark = '  ✗';
    } else if (answered) {
      textColor = AppC.text54;
    }
    return GestureDetector(
      onTap: () => _pick(oi),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(10), border: Border.all(color: border)),
        child: Text('${String.fromCharCode(65 + oi)}. $text$mark', style: TextStyle(color: textColor, fontSize: 14, height: 1.3)),
      ),
    );
  }

  Widget _resultView() {
    final total = widget.questions.length;
    var correct = 0;
    var wrong = 0;
    for (var i = 0; i < total; i++) {
      if (_answers[i] == null) continue;
      if (_answers[i] == widget.questions[i].correctIndex) {
        correct++;
      } else {
        wrong++;
      }
    }
    final pct = total == 0 ? 0 : correct * 100 / total;
    final String msg;
    if (pct >= 80) {
      msg = 'Excellent! 🔥 / शानदार!';
    } else if (pct >= 50) {
      msg = 'Good, a little more! 💪 / अच्छा है, थोड़ा और!';
    } else {
      msg = 'No worries, practice daily 🚀 / कोई बात नहीं, रोज़ अभ्यास करो';
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFFF66), Color(0xFFFFFF29)]),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Text('$correct / $total', style: const TextStyle(color: AppC.onGold, fontWeight: FontWeight.bold, fontSize: 40)),
              const Text('Correct answers / सही जवाब', style: TextStyle(color: AppC.onGold, fontSize: 13)),
              const SizedBox(height: 10),
              Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: AppC.onGold, fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Wrong questions were added to the "Smart Revision" automatically. / गलत सवाल अपने आप Smart Revision में चले गए हैं।',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppC.muted, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () => ScoreShare.open(
            context,
            ScoreShareData(
              title: widget.title,
              big: '$correct / $total',
              bigLabel: 'Correct answers',
              stats: [
                ['Accuracy', '${pct.toStringAsFixed(0)}%'],
                ['Correct', '$correct'],
                ['Wrong', '$wrong'],
              ],
            ),
          ),
          icon: const Icon(Icons.share),
          label: const Text('Share Score Card / स्कोर कार्ड शेयर करें'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppC.accent,
            side: BorderSide(color: AppC.accent),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        ElevatedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
      ],
    );
  }
}
