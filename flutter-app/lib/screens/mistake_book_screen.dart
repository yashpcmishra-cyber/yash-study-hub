import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../app_colors.dart';
import '../services/mock_rank_service.dart';
import '../services/study_store.dart';
import '../widgets/state_views.dart';

/// Mistake Book / गलती नोटबुक (Web YSH PLUS 2 `yMistakeBook` + `yMbPrint`).
/// Saved mistakes ko subject ke hisab se filter karke seedhe Android Print / Save as PDF
/// dialog kholta hai (aur Share fallback bhi deta hai).
class MistakeBookScreen extends StatefulWidget {
  const MistakeBookScreen({super.key});

  @override
  State<MistakeBookScreen> createState() => _MistakeBookScreenState();
}

class _MistakeBookScreenState extends State<MistakeBookScreen> {
  static const MethodChannel _printChannel = MethodChannel('com.yashstudyhub.app/print');

  bool _loading = true;
  bool _hindi = false;
  bool _busy = false;
  String _selectedSubject = ''; // '' = All subjects
  List<SavedQuestion> _mistakes = <SavedQuestion>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await StudyStore.mistakes();
    if (!mounted) return;
    setState(() {
      _mistakes = list;
      _loading = false;
    });
  }

  String _subOf(SavedQuestion x) => x.subject.trim().isEmpty ? 'General' : x.subject.trim();

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  String _buildHtml(List<SavedQuestion> filtered) {
    final buf = StringBuffer();
    buf.writeln('<!doctype html><html><head><meta charset="utf-8">');
    buf.writeln('<title>Yash Study Hub — Mistake Book</title>');
    buf.writeln('<style>body{font-family:sans-serif;padding:16px;max-width:800px;margin:auto;color:#111}'
        'h2{margin-top:0}.q{break-inside:avoid;page-break-inside:avoid;border-bottom:1px solid #ccc;padding:10px 0}'
        '.ok{color:#0a7a2f;font-weight:700}.ex{font-size:13px;color:#444}</style>');
    buf.writeln('</head><body>');
    buf.writeln('<h2>Yash Study Hub — Mistake Book${_selectedSubject.isNotEmpty ? ' · ${_esc(_selectedSubject)}' : ''}</h2>');
    for (var i = 0; i < filtered.length; i++) {
      final q = filtered[i].question;
      final text = mockText(q, _hindi);
      final opts = mockOptions(q, _hindi);
      final exp = mockExplanation(q, _hindi);
      final ansLetter = (q.correctIndex >= 0 && q.correctIndex < 26)
          ? String.fromCharCode(65 + q.correctIndex)
          : '';
      buf.writeln('<div class="q"><p><b>${i + 1}.</b> ${_esc(text)}</p><ol type="A">');
      for (var j = 0; j < opts.length; j++) {
        final cls = j == q.correctIndex ? ' class="ok"' : '';
        buf.writeln('<li$cls>${_esc(opts[j])}</li>');
      }
      buf.writeln('</ol><p class="ex">Ans: $ansLetter${exp.isNotEmpty ? ' — ${_esc(exp)}' : ''}</p></div>');
    }
    buf.writeln('</body></html>');
    return buf.toString();
  }

  /// Seedhe native Android Print / Save as PDF dialog kholta hai (Web `yMbPrint` jaisa).
  Future<void> _printOrSavePdf() async {
    if (_busy) return;
    final filtered = _mistakes.where((x) => _selectedSubject.isEmpty || _subOf(x) == _selectedSubject).toList();
    if (filtered.isEmpty) return;

    setState(() => _busy = true);
    try {
      final html = _buildHtml(filtered);
      final title = _selectedSubject.isEmpty
          ? 'Yash Study Hub - Mistake Book'
          : 'Mistake Book - $_selectedSubject';
      await _printChannel.invokeMethod<bool>('printHtml', <String, String>{
        'html': html,
        'title': title,
      });
    } catch (_) {
      // Fallback: agar device par native print unavailable ho to HTML share kar dein.
      if (mounted) {
        await _shareHtmlFile(filtered);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareHtmlFile(List<SavedQuestion> filtered) async {
    try {
      final html = _buildHtml(filtered);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/yash-study-hub-mistake-book.html');
      await file.writeAsString(html);
      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'text/html')],
        subject: 'Yash Study Hub — Mistake Book',
        text: 'Yash Study Hub Mistake Book (${filtered.length} questions).',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export nahi ho paya: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, int> counts = <String, int>{};
    for (final x in _mistakes) {
      final k = _subOf(x);
      counts[k] = (counts[k] ?? 0) + 1;
    }
    final subjects = counts.keys.toList()..sort();
    if (_selectedSubject.isNotEmpty && !counts.containsKey(_selectedSubject)) {
      _selectedSubject = '';
    }
    final filtered = _mistakes.where((x) => _selectedSubject.isEmpty || _subOf(x) == _selectedSubject).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Mistake Book / गलती नोटबुक')),
      body: _loading
          ? const LoadingView()
          : _mistakes.isEmpty
              ? const EmptyView(
                  'Abhi koi galat sawal save nahi hai. Mock Test ya Daily Quiz dein.\nअभी कोई गलत सवाल सेव नहीं है।',
                )
              : ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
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
                          Text(
                            '${_mistakes.length} saved mistakes',
                            style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            value: _selectedSubject,
                            dropdownColor: AppC.card,
                            style: TextStyle(color: AppC.text),
                            decoration: const InputDecoration(
                              labelText: 'Subject / विषय',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem(value: '', child: Text('All subjects / सभी विषय')),
                              for (final s in subjects)
                                DropdownMenuItem(value: s, child: Text('$s (${counts[s]})')),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedSubject = v);
                            },
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Text('Language:', style: TextStyle(color: AppC.muted, fontSize: 12.5)),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('English'),
                                selected: !_hindi,
                                onSelected: (_) => setState(() => _hindi = false),
                              ),
                              const SizedBox(width: 6),
                              ChoiceChip(
                                label: const Text('हिंदी'),
                                selected: _hindi,
                                onSelected: (_) => setState(() => _hindi = true),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _busy ? null : _printOrSavePdf,
                              icon: const Icon(Icons.picture_as_pdf_outlined),
                              label: Text(_busy ? 'Opening PDF…' : 'Print / Save as PDF (${filtered.length})'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Sahi option hara dikhega, saath mein explanation. Print screen mein "Save as PDF" chunein.',
                            style: TextStyle(color: AppC.muted, fontSize: 12, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Preview (${filtered.length})',
                      style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < filtered.length && i < 30; i++) _previewCard(i + 1, filtered[i]),
                    if (filtered.length > 30)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '+ ${filtered.length - 30} more questions included in PDF.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppC.muted, fontSize: 12),
                        ),
                      ),
                  ],
                ),
    );
  }

  Widget _previewCard(int num, SavedQuestion item) {
    final q = item.question;
    final opts = mockOptions(q, _hindi);
    final ansText = (q.correctIndex >= 0 && q.correctIndex < opts.length) ? opts[q.correctIndex] : '';
    final exp = mockExplanation(q, _hindi);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppC.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$num. ${mockText(q, _hindi)}',
            style: TextStyle(color: AppC.text, fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.35),
          ),
          if (ansText.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '✓ $ansText',
              style: TextStyle(color: AppC.green, fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
          ],
          if (exp.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(exp, style: TextStyle(color: AppC.muted, fontSize: 12, height: 1.35)),
          ],
        ],
      ),
    );
  }
}
