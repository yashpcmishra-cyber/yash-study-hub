import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/firestore_service.dart';
import '../services/mock_rank_service.dart';
import '../services/recent_store.dart';
import '../services/study_store.dart';
import 'mock_test_scorecard_screen.dart';
import '../widgets/space_background.dart';
import '../widgets/di_image.dart';
import '../widgets/math_text.dart';
import '../widgets/scratchpad_overlay.dart';

import '../app_colors.dart';

/// Exam-style screen: ek screen par ek question, upar countdown timer,
/// neeche Previous / Clear / Next. Answer submit ke baad hi dikhte hain.
/// Purane tests (bina time / Hindi) bhi chalte hain: timer ki jagah elapsed
/// time dikhta hai aur Hindi toggle chhup jata hai.
class MockTestAttemptScreen extends StatefulWidget {
  final MockTestModel test;

  /// Smart Revision ka topic-wise Mock: galat sawal (isi order me, [test.questions]
  /// ke barabar). Null = normal mock test. Revision mode me kuch bhi Firestore me
  /// save nahi hota (na score, na rank) - sab sirf phone me.
  final List<SavedQuestion>? revisionItems;

  const MockTestAttemptScreen({super.key, required this.test, this.revisionItems});

  @override
  State<MockTestAttemptScreen> createState() => _MockTestAttemptScreenState();
}

class _MockTestAttemptScreenState extends State<MockTestAttemptScreen> {
  static const String _kResumePref = 'ysh_mock_resume';

  late final List<int?> _answers;
  late final List<bool> _marked;
  late final List<int> _qTimes;
  late final bool _timed;
  late final bool _hasHindi;
  late DateTime _startedAt;
  DateTime _qEnteredAt = DateTime.now();
  final _fs = FirestoreService();
  final _identityController = TextEditingController();
  final _scratch = ScratchpadController();
  Timer? _ticker;

  int _index = 0;
  bool _hindi = false;
  bool _submitting = false;
  bool _landscape = false;
  int _secondsShown = 0; // timed: bacha hua time, untimed: beeta hua time

  String get _resumeKey {
    final buf = StringBuffer();
    for (final q in widget.test.questions) {
      final t = q.text;
      buf.write(t.length > 40 ? t.substring(0, 40) : t);
      buf.write('|');
    }
    buf.write(widget.test.title);
    final s = buf.toString();
    int h = 0;
    for (var i = 0; i < s.length; i++) {
      h = ((h * 31) + s.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return '${h}_${widget.test.questions.length}';
  }

  void _flushQTime() {
    if (_submitting || _qTimes.isEmpty) return;
    final now = DateTime.now();
    final sec = now.difference(_qEnteredAt).inSeconds.clamp(0, 300).toInt();
    if (_index >= 0 && _index < _qTimes.length) {
      _qTimes[_index] = _qTimes[_index] + sec;
    }
    _qEnteredAt = now;
  }

  Future<void> _saveResume() async {
    if (_submitting || widget.revisionItems != null || widget.test.questions.isEmpty) return;
    _flushQTime();
    try {
      final p = await SharedPreferences.getInstance();
      final payload = <String, dynamic>{
        'k': _resumeKey,
        'id': widget.test.id,
        'title': widget.test.title,
        'test': widget.test.toMap(),
        'ans': _answers,
        'rm': _marked,
        'i': _index,
        'el': DateTime.now().difference(_startedAt).inMilliseconds,
        'qt': _qTimes,
        'at': DateTime.now().millisecondsSinceEpoch,
      };
      await p.setString(_kResumePref, jsonEncode(payload));
    } catch (_) {}
  }

  Future<void> _clearResume() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kResumePref);
    } catch (_) {}
  }

  Future<void> _checkResume() async {
    if (widget.revisionItems != null || widget.test.questions.isEmpty) return;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kResumePref);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      if (decoded['k'] != _resumeKey) return;
      final at = (decoded['at'] is num) ? (decoded['at'] as num).toInt() : 0;
      if (DateTime.now().millisecondsSinceEpoch - at >= 21600000) return; // 6 hours
      final savedAns = decoded['ans'];
      if (savedAns is! List || savedAns.length != widget.test.questions.length) return;
      if (!mounted) return;
      final resume = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dc) => AlertDialog(
          backgroundColor: AppC.card,
          title: Text('Resume test?', style: TextStyle(color: AppC.text)),
          content: Text(
            'Aapka adhura test mila: ${widget.test.title}\nWahin se resume karein? / जहाँ छोड़ा था वहीं से शुरू करें?',
            style: TextStyle(color: AppC.muted),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc, false), child: const Text('Start Fresh')),
            ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: const Text('Resume')),
          ],
        ),
      );
      if (!mounted) return;
      if (resume == true) {
        final elMs = (decoded['el'] is num) ? (decoded['el'] as num).toInt() : 0;
        final savedIdx = (decoded['i'] is num) ? (decoded['i'] as num).toInt() : 0;
        final savedQt = decoded['qt'];
        final savedRm = decoded['rm'];
        setState(() {
          for (var idx = 0; idx < _answers.length; idx++) {
            final v = savedAns[idx];
            _answers[idx] = v is num ? v.toInt() : null;
          }
          if (savedRm is List && savedRm.length == _marked.length) {
            for (var idx = 0; idx < _marked.length; idx++) {
              _marked[idx] = savedRm[idx] == true;
            }
          }
          if (savedQt is List && savedQt.length == _qTimes.length) {
            for (var idx = 0; idx < _qTimes.length; idx++) {
              final v = savedQt[idx];
              _qTimes[idx] = v is num ? v.toInt() : 0;
            }
          }
          _index = savedIdx.clamp(0, widget.test.questions.length - 1).toInt();
          _startedAt = DateTime.now().subtract(Duration(milliseconds: elMs.clamp(0, 86400000).toInt()));
          _qEnteredAt = DateTime.now();
          _secondsShown = _timed ? (widget.test.durationMinutes * 60 - _elapsed).clamp(0, widget.test.durationMinutes * 60).toInt() : _elapsed;
        });
      } else {
        await _clearResume();
      }
    } catch (_) {}
  }

  void _jumpTo(int nextIdx) {
    _flushQTime();
    setState(() => _index = nextIdx);
    _saveResume();
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() => spaceBackgroundPause.value++);
    _answers = List<int?>.filled(widget.test.questions.length, null);
    _marked = List<bool>.filled(widget.test.questions.length, false);
    _qTimes = List<int>.filled(widget.test.questions.length, 0);
    if (widget.revisionItems == null && widget.test.id.isNotEmpty) {
      RecentStore.record(kind: 'mock', emoji: '📝', title: widget.test.title, urlOrId: widget.test.id);
    }
    _timed = widget.test.durationMinutes > 0;
    _hasHindi = mockHasHindi(widget.test);
    _startedAt = DateTime.now();
    _qEnteredAt = DateTime.now();
    _secondsShown = _timed ? widget.test.durationMinutes * 60 : 0;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkResume();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _identityController.dispose();
    _scratch.dispose();
    // Test se bahar aate hi phone ki status/navigation bar wapas.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    Future.microtask(() => spaceBackgroundPause.value--);
    super.dispose();
  }

  // Landscape me phone ki status bar chhupa do (upar ki navy patti bottom jitni
  // patli rahe). Upar se swipe karne par bar kuch der ke liye wapas aati hai.
  void _applyOrientation(bool landscape) {
    if (landscape == _landscape) return;
    _landscape = landscape;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (landscape) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
      }
    });
  }

  int get _elapsed => DateTime.now().difference(_startedAt).inSeconds;

  // Time system clock se nikalta hai, isliye app background me jaye tab bhi
  // timer sahi rehta hai.
  void _tick() {
    if (!mounted || _submitting) return;
    if (_timed) {
      final left = widget.test.durationMinutes * 60 - _elapsed;
      if (left <= 0) {
        setState(() => _secondsShown = 0);
        _submit(auto: true);
        return;
      }
      setState(() => _secondsShown = left);
    } else {
      setState(() => _secondsShown = _elapsed);
    }
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppC.card,
        title: Text('Leave the test?', style: TextStyle(color: AppC.text)),
        content: Text('Your answers will be lost.', style: TextStyle(color: AppC.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Stay')),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Leave')),
        ],
      ),
    );
    if (leave == true && mounted) {
      await _saveResume();
      _ticker?.cancel();
      if (mounted) Navigator.of(context).pop();
    }
  }

  void _toggleMark() {
    if (_submitting || _marked.isEmpty) return;
    setState(() => _marked[_index] = !_marked[_index]);
    _saveResume();
  }

  void _openPalette() {
    var filter = 'all'; // all | left | mrk
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppC.card,
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final ansCnt = _answers.where((a) => a != null).length;
          final mrkCnt = _marked.where((m) => m).length;
          final leftCnt = _answers.length - ansCnt;
          final indices = <int>[
            for (var i = 0; i < _answers.length; i++)
              if (filter == 'all' ||
                  (filter == 'left' && _answers[i] == null) ||
                  (filter == 'mrk' && _marked[i]))
                i,
          ];
          Widget fTab(String key, String label) {
            final on = filter == key;
            return Expanded(
              child: GestureDetector(
                onTap: () => setSheetState(() => filter = key),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on ? AppC.gold : AppC.card2,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: on ? AppC.accent : AppC.line),
                  ),
                  child: Text(label, style: TextStyle(color: on ? AppC.onGold : AppC.text, fontWeight: FontWeight.bold, fontSize: 11.5)),
                ),
              ),
            );
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Jump to question', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('🟢 $ansCnt Answered  •  🟣 $mrkCnt Review  •  ⚪ $leftCnt Left', style: TextStyle(color: AppC.muted, fontSize: 11)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      fTab('all', 'All (${_answers.length})'),
                      const SizedBox(width: 6),
                      fTab('left', '⚪ $leftCnt'),
                      const SizedBox(width: 6),
                      fTab('mrk', '🟣 $mrkCnt'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: indices.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Center(child: Text('Is filter mein koi sawal nahi.', style: TextStyle(color: AppC.muted, fontSize: 12.5))),
                          )
                        : SingleChildScrollView(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: indices.map((i) {
                                final answered = _answers[i] != null;
                                final marked = _marked[i];
                                final current = i == _index;
                                final bg = marked
                                    ? Colors.deepPurple
                                    : (answered ? Colors.green.shade700 : AppC.card2);
                                final border = current
                                    ? AppC.accent
                                    : (marked && answered ? Colors.greenAccent : AppC.text24);
                                return GestureDetector(
                                  onTap: () {
                                    Navigator.pop(sheetContext);
                                    _jumpTo(i);
                                  },
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: bg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: border, width: (current || (marked && answered)) ? 2 : 1),
                                    ),
                                    child: Text(
                                      '${i + 1}',
                                      style: TextStyle(color: (answered || marked) ? Colors.white : AppC.text, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // auto = true: time khatam, bina poochhe submit.
  Future<void> _submit({bool auto = false}) async {
    if (_submitting) return;

    final prefs = await SharedPreferences.getInstance();
    if (_submitting || !mounted) return;
    final isRevision = widget.revisionItems != null;
    // Revision mode me teacher ko score nahi bhejna, isliye naam / email nahi poochhte.
    final savedIdentity = isRevision ? 'revision' : (prefs.getString('student_email') ?? prefs.getString('attempt_identity') ?? '').trim();

    if (auto) {
      setState(() => _submitting = true);
      // Koi dialog / bottom sheet khula ho to band karo.
      Navigator.of(context, rootNavigator: true).popUntil((r) => r is! PopupRoute);
    } else {
      final unanswered = _answers.where((a) => a == null).length;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppC.card,
          title: Text('Submit the test?', style: TextStyle(color: AppC.text)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                unanswered > 0
                    ? '$unanswered questions are still unanswered. You can\u2019t go back after submitting.'
                    : 'You can\u2019t go back after submitting. Please confirm.',
                style: TextStyle(color: AppC.muted),
              ),
              if (savedIdentity.isEmpty) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _identityController,
                  style: TextStyle(color: AppC.text),
                  decoration: const InputDecoration(
                    labelText: 'Your name or email (optional)',
                    helperText: 'So your teacher can see your score',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Submit')),
          ],
        ),
      );
      // Dialog ke dauran timer khatam ho gaya to auto-submit pehle hi chal chuka hai.
      if (proceed != true || _submitting || !mounted) return;
      setState(() => _submitting = true);
    }

    _flushQTime();
    _ticker?.cancel();
    await _clearResume();
    final r = MockResult.compute(widget.test, _answers);
    var timeTaken = _elapsed;
    if (_timed && timeTaken > widget.test.durationMinutes * 60) timeTaken = widget.test.durationMinutes * 60;

    var identity = savedIdentity;
    if (identity.isEmpty) {
      identity = _identityController.text.trim();
      if (identity.isNotEmpty) {
        try {
          await prefs.setString('attempt_identity', identity);
        } catch (_) {
          // not important
        }
      }
    }
    if (identity.isEmpty) identity = 'anonymous';
    // The profile name saved at login (empty if the student never logged in). It lets the teacher see WHO attempted.
    final studentName = (prefs.getString('student_name') ?? '').trim();

    // Teacher ke liye score save karna student ka result kabhi nahi rokta.
    String? note;
    try {
      if (!isRevision) {
        await _fs
            .saveMockAttempt(
              studentEmail: identity,
              mockTestId: widget.test.id,
              mockTestTitle: widget.test.title,
              score: r.correct,
              total: widget.test.questions.length,
              answers: _answers,
              studentName: studentName,
              subject: widget.test.subject,
              folderId: widget.test.folderId,
            )
            .timeout(const Duration(seconds: 8));
      }
    } on TimeoutException {
      note = 'You seem to be offline \u2014 your score will be sent to your teacher automatically when you are back online.';
    } catch (_) {
      note = 'Your score could not be sent to your teacher this time.';
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => MockTestScorecardScreen(
        test: widget.test,
        answers: List<int?>.from(_answers),
        timeTakenSec: timeTaken,
        autoSubmitted: auto,
        note: note,
        revisionItems: widget.revisionItems,
        questionTimesSec: List<int>.from(_qTimes),
      ),
    ));
  }

  void _goNextOrSubmit() {
    if (_index >= widget.test.questions.length - 1) {
      _submit();
    } else {
      _jumpTo(_index + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final test = widget.test;
    final total = test.questions.length;
    final land = MediaQuery.orientationOf(context) == Orientation.landscape;
    _applyOrientation(land);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmLeave();
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent || _submitting || total == 0) return KeyEventResult.ignored;
          final key = event.logicalKey;
          if (key == LogicalKeyboardKey.arrowRight) {
            if (_index < total - 1) _jumpTo(_index + 1);
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.arrowLeft) {
            if (_index > 0) _jumpTo(_index - 1);
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.keyM) {
            _toggleMark();
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.keyC) {
            if (_answers[_index] != null) {
              setState(() => _answers[_index] = null);
              _saveResume();
            }
            return KeyEventResult.handled;
          }
          int? optIdx;
          if (key == LogicalKeyboardKey.keyA || key == LogicalKeyboardKey.digit1) optIdx = 0;
          if (key == LogicalKeyboardKey.keyB || key == LogicalKeyboardKey.digit2) optIdx = 1;
          if (key == LogicalKeyboardKey.keyC) optIdx = null;
          if (key == LogicalKeyboardKey.keyD || key == LogicalKeyboardKey.digit4) optIdx = 3;
          if (key == LogicalKeyboardKey.digit3) optIdx = 2;
          if (optIdx != null && optIdx < mockOptions(widget.test.questions[_index], _hindi).length) {
            setState(() => _answers[_index] = optIdx);
            _saveResume();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Scaffold(
        backgroundColor: AppC.bg,
        appBar: AppBar(
          // Landscape: slim bar carries title + Q/marks/answered + timer +
          // palette + language toggle + Submit, keeping the question area clean
          // (question only, matching Web).
          toolbarHeight: land ? 38 : null,
          leadingWidth: land ? 40 : null,
          titleSpacing: land ? 0 : null,
          title: land && total > 0
              ? Row(
                  children: [
                    Flexible(
                      flex: 2,
                      child: Text(
                        test.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      flex: 3,
                      child: Text(
                        _marksLine(total, includeAnswered: true),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _timerRow(onBar: true),
                  ],
                )
              : Text(test.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            if (total > 0)
              IconButton(
                tooltip: 'Rough Sheet / Scratchpad',
                visualDensity: land ? VisualDensity.compact : null,
                padding: land ? EdgeInsets.zero : null,
                constraints: land ? const BoxConstraints(minWidth: 34, minHeight: 34) : null,
                iconSize: land ? 20 : null,
                icon: const Icon(Icons.draw_rounded),
                onPressed: () => _scratch.toggle(),
              ),
            if (total > 0)
              IconButton(
                tooltip: 'Questions',
                visualDensity: land ? VisualDensity.compact : null,
                padding: land ? EdgeInsets.zero : null,
                constraints: land ? const BoxConstraints(minWidth: 34, minHeight: 34) : null,
                iconSize: land ? 20 : null,
                icon: const Icon(Icons.grid_view_rounded),
                onPressed: _openPalette,
              ),
            if (land && total > 0 && _hasHindi) ...[
              const SizedBox(width: 4),
              Center(child: _langToggle(onBar: true)),
            ],
            const SizedBox(width: 6),
            Center(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppC.gold,
                  foregroundColor: AppC.onGold,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(horizontal: land ? 12 : 14, vertical: land ? 4 : 6),
                  minimumSize: Size(0, land ? 28 : 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _submitting ? null : () => _submit(),
                child: Text('Submit', style: TextStyle(fontWeight: FontWeight.w700, fontSize: land ? 12.5 : 13)),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: total == 0
            ? Center(child: Text('This test has no questions yet', style: TextStyle(color: AppC.muted)))
            : Stack(
                children: [
                  land ? _landscapeBody(total) : _body(total),
                  ScratchpadOverlay(controller: _scratch),
                ],
              ),
      ),
      ),
    );
  }

  Widget _body(int total) {
    final q = widget.test.questions[_index];
    final opts = mockOptions(q, _hindi);
    return Column(
      children: [
        _header(total),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _passageBox(q),
                MathText(mockText(q, _hindi), style: TextStyle(color: AppC.text, fontSize: 16, fontWeight: FontWeight.w600, height: 1.4)),
                const SizedBox(height: 16),
                for (var oi = 0; oi < opts.length; oi++) _optionTile(oi, opts[oi]),
              ],
            ),
          ),
        ),
        _bottomBar(total),
      ],
    );
  }

  // Reasoning: Directions / puzzle information shared by a group of questions.
  // Nothing is shown for other subjects (their questions have no passage).
  Widget _passageBox(MockQuestion q, {bool compact = false}) {
    final p = mockPassage(q, _hindi);
    final img = q.passageImage.trim();
    if (p.isEmpty && img.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(compact ? 8 : 12),
      decoration: BoxDecoration(color: AppC.card2, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppC.text12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (p.isNotEmpty) MathText(p, style: TextStyle(color: AppC.text70, fontSize: compact ? 12.5 : 14, height: 1.4)),
          if (img.isNotEmpty) Padding(padding: EdgeInsets.only(top: p.isNotEmpty ? 8 : 0), child: DiImage(url: img)),
        ],
      ),
    );
  }

  String _marksLine(int total, {bool includeAnswered = false}) {
    final t = widget.test;
    final base = 'Q ${_index + 1}/$total \u2022 +${fmtMarks(t.marksPerQuestion)}'
        '${t.negativeMarks > 0 ? ' / \u2212${fmtMarks(t.negativeMarks)}' : ''}';
    if (!includeAnswered) return base;
    final answered = _answers.where((a) => a != null).length;
    return '$base \u2022 $answered/$total answered';
  }

  Widget _timerRow({bool onBar = false}) {
    final lowTime = _timed && _secondsShown <= 60;
    // Top bar (landscape) dark navy hoti hai, isliye wahan yellow/red.
    final cAccent = onBar ? const Color(0xFFFFFF29) : AppC.accent;
    final cText = onBar ? cAccent : AppC.text;
    final cRed = onBar ? Colors.redAccent : AppC.red;
    final cMuted = onBar ? Colors.white70 : AppC.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.timer_outlined, size: onBar ? 16 : 18, color: lowTime ? cRed : cAccent),
        const SizedBox(width: 4),
        Text(
          fmtDuration(_secondsShown),
          style: TextStyle(color: lowTime ? cRed : cText, fontWeight: FontWeight.bold, fontSize: onBar ? 14.5 : 16),
        ),
        if (!_timed) Text('  (no limit)', style: TextStyle(color: cMuted, fontSize: 11)),
      ],
    );
  }

  Widget _langToggle({bool onBar = false}) {
    return Container(
      decoration: BoxDecoration(border: Border.all(color: onBar ? Colors.white24 : AppC.text24), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _langBtn('EN', !_hindi, () => setState(() => _hindi = false), onBar: onBar),
          _langBtn('\u0939\u093f\u0902', _hindi, () => setState(() => _hindi = true), onBar: onBar),
        ],
      ),
    );
  }

  /// Landscape layout: question on the left (wide), options on the right
  /// (narrow, ~32% of the width, kept between 200 and 300 px), each side
  /// scrolls on its own, slim bottom bar. Whole question + options fit on
  /// one screen without wasting the top half.
  Widget _landscapeBody(int total) {
    final q = widget.test.questions[_index];
    final opts = mockOptions(q, _hindi);
    return Column(
      children: [
        Expanded(
          child: SafeArea(
            top: false,
            bottom: false,
            child: LayoutBuilder(
              builder: (context, box) {
                // Options column: chhota; baaki saari jagah question ko.
                final optW = (box.maxWidth * 0.32).clamp(200.0, 300.0).toDouble();
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _passageBox(q, compact: true),
                            MathText(mockText(q, _hindi), style: TextStyle(color: AppC.text, fontSize: 15, fontWeight: FontWeight.w600, height: 1.38)),
                          ],
                        ),
                      ),
                    ),
                    VerticalDivider(width: 1, thickness: 1, color: AppC.text12),
                    SizedBox(
                      width: optW,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                        child: Column(
                          children: [
                            for (var oi = 0; oi < opts.length; oi++) _optionTile(oi, opts[oi], compact: true),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        _bottomBar(total, compact: true),
      ],
    );
  }

  Widget _header(int total) {
    final lowTime = _timed && _secondsShown <= 60;
    final marksLine = _marksLine(total);
    return Container(
      color: AppC.card2,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.timer_outlined, size: 18, color: lowTime ? AppC.red : AppC.accent),
                  const SizedBox(width: 4),
                  Text(
                    fmtDuration(_secondsShown),
                    style: TextStyle(color: lowTime ? AppC.red : AppC.text, fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                  if (!_timed) Text('  (no limit)', style: TextStyle(color: AppC.muted, fontSize: 11)),
                ]),
                const SizedBox(height: 2),
                Text(marksLine, style: TextStyle(color: AppC.muted, fontSize: 12)),
              ],
            ),
          ),
          if (_hasHindi) _langToggle(),
        ],
      ),
    );
  }

  Widget _langBtn(String label, bool active, VoidCallback onTap, {bool onBar = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: onBar ? 8 : 12, vertical: onBar ? 4 : 6),
        decoration: BoxDecoration(color: active ? AppC.gold : Colors.transparent, borderRadius: BorderRadius.circular(7)),
        child: Text(label, style: TextStyle(color: active ? AppC.onGold : (onBar ? Colors.white70 : AppC.text70), fontWeight: FontWeight.bold, fontSize: onBar ? 12 : 13)),
      ),
    );
  }

  Widget _optionTile(int oi, String text, {bool compact = false}) {
    final selected = _answers[_index] == oi;
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 6 : 10),
      child: GestureDetector(
        onTap: () {
          setState(() => _answers[_index] = oi);
          _saveResume();
        },
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(compact ? 8 : 12),
          decoration: BoxDecoration(
            color: selected ? AppC.goldWash2 : AppC.card2,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppC.accent : AppC.text24, width: selected ? 2 : 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? AppC.gold : Colors.transparent,
                  border: Border.all(color: selected ? AppC.accent : AppC.text54),
                ),
                child: Text(
                  String.fromCharCode(65 + oi),
                  style: TextStyle(color: selected ? AppC.onGold : AppC.text70, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: MathText(text, style: TextStyle(color: AppC.text, fontSize: 14, height: 1.3))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(int total, {bool compact = false}) {
    final last = _index >= total - 1;
    final pad = EdgeInsets.symmetric(horizontal: 4, vertical: compact ? 3 : 12);
    // Compact (landscape): Material ka 48px tap-target aur min height hata do,
    // warna button chhota dikhne par bhi bottom patti 56px ki hi rehti hai.
    final Size? minSize = compact ? const Size(0, 30) : null;
    final MaterialTapTargetSize? tap = compact ? MaterialTapTargetSize.shrinkWrap : null;
    return SafeArea(
      top: false,
      child: Container(
        color: AppC.card2,
        padding: EdgeInsets.fromLTRB(12, compact ? 2 : 8, 12, compact ? 2 : 8),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: pad, minimumSize: minSize, tapTargetSize: tap),
                onPressed: _index > 0 ? () => _jumpTo(_index - 1) : null,
                child: const Text('Previous'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: pad, minimumSize: minSize, tapTargetSize: tap),
                onPressed: _answers[_index] != null
                    ? () {
                        setState(() => _answers[_index] = null);
                        _saveResume();
                      }
                    : null,
                child: const Text('Clear'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: pad,
                  minimumSize: minSize,
                  tapTargetSize: tap,
                  backgroundColor: _marked[_index] ? Colors.deepPurple : null,
                  foregroundColor: _marked[_index] ? Colors.white : null,
                ),
                onPressed: _toggleMark,
                child: Text(_marked[_index] ? '🟣 Marked' : '🔖 Review', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(padding: pad, minimumSize: minSize, tapTargetSize: tap),
                onPressed: _submitting ? null : _goNextOrSubmit,
                child: Text(last ? 'Submit' : 'Next'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
