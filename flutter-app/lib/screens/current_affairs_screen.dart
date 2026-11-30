import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../models/models.dart';
import '../services/admin_session.dart';
import '../services/ca_image_service.dart';
import '../services/firestore_service.dart';
import '../utils/open_link.dart';
import '../widgets/depth_card.dart';
import '../widgets/net_image.dart';
import '../widgets/state_views.dart';

/// C.Affairs tab: Daily One-Liners (News tab Web ki tarah hata diya gaya hai).
class CurrentAffairsScreen extends StatelessWidget {
  const CurrentAffairsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Current Affairs')),
      body: const DailyCaView(),
    );
  }
}

class DailyCaView extends StatefulWidget {
  const DailyCaView({super.key});

  @override
  State<DailyCaView> createState() => _DailyCaViewState();
}

class _DailyCaViewState extends State<DailyCaView> {
  final _fs = FirestoreService();
  late final List<DateTime> _days;
  int _dayIndex = 0;
  String _topic = 'all';
  String _lang = 'both'; // both | hi | en
  bool _picsOn = true;
  bool _recallMode = false;
  final Set<String> _revealed = <String>{};
  late Stream<List<DailyCAModel>> _stream;
  bool _fallbackTried = false;
  String? _note;

  static const List<String> _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  @override
  void initState() {
    super.initState();
    // India ki date (IST = UTC+5:30), taaki script ki date se hamesha mile.
    final ist = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    _days = List<DateTime>.generate(7, (i) => ist.subtract(Duration(days: i)));
    _stream = _fs.streamDailyCA(_keyOf(_days[0]));
    _loadPicsPref();
  }

  Future<void> _loadPicsPref() async {
    final on = await CaImageService.isEnabled();
    if (mounted && on != _picsOn) setState(() => _picsOn = on);
  }

  Future<void> _togglePics() async {
    final next = !_picsOn;
    setState(() => _picsOn = next);
    await CaImageService.setEnabled(next);
  }

  static String _keyOf(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _dayLabel(int i) {
    if (i == 0) return 'Today';
    if (i == 1) return 'Yesterday';
    final d = _days[i];
    return '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]}';
  }

  String _topicLabel(String key) {
    final pair = kDailyCaTopics[key] ?? kDailyCaTopics['misc']!;
    return _lang == 'hi' ? pair[1] : pair[0];
  }

  void _selectDay(int i, {bool auto = false}) {
    setState(() {
      _dayIndex = i;
      _topic = 'all';
      _note = auto ? 'Today\u2019s lines are not available yet \u2014 showing ${_dayLabel(i)} / आज की लाइनें अभी उपलब्ध नहीं हैं \u2014 ${_dayLabel(i)} की दिखा रहे हैं' : null;
      _stream = _fs.streamDailyCA(_keyOf(_days[i]));
    });
  }

  // If Today is empty, automatically show the latest day (out of the last 3 days)
  // so the screen is never empty. Runs only once.
  Future<void> _tryFallback() async {
    for (var i = 1; i < 4 && i < _days.length; i++) {
      try {
        final list = await _fs.streamDailyCA(_keyOf(_days[i])).first;
        if (!mounted) return;
        if (list.isNotEmpty) {
          _selectDay(i, auto: true);
          return;
        }
      } catch (_) {
        return;
      }
    }
  }

  Future<void> _refresh() async {
    setState(() => _stream = _fs.streamDailyCA(_keyOf(_days[_dayIndex])));
    await Future<void>.delayed(const Duration(milliseconds: 600));
  }

  Future<void> _confirmDelete(DailyCAModel item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this line?'),
        content: Text(item.en.isNotEmpty ? item.en : item.hi, maxLines: 4, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _fs.deleteDailyCA(item.date, item.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete: $e')));
    }
  }

  Widget _chip(String label, bool on, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: on ? AppC.gold : AppC.cardA60,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? AppC.accent : AppC.glass33),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: on ? AppC.onGold : AppC.text,
              fontSize: 12,
              fontWeight: on ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  static final RegExp _maskRe = RegExp(r'(\b\d+(?:[.,]\d+)?%?\b|\b[A-Z][a-z]{3,}(?:\s+[A-Z][a-z]{2,}){1,2}\b)');

  Widget _caRichText(String keyPrefix, String text, TextStyle style) {
    if (!_recallMode) return Text(text, style: style);
    final matches = _maskRe.allMatches(text).toList();
    if (matches.isEmpty) {
      final words = text.split(' ');
      if (words.length <= 5) return Text(text, style: style);
      final mid = words.length ~/ 2;
      final key = '${keyPrefix}_mid';
      final shown = _revealed.contains(key);
      return Text.rich(TextSpan(style: style, children: [
        TextSpan(text: '${words.take(mid).join(' ')} '),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
            onTap: () => setState(() => shown ? _revealed.remove(key) : _revealed.add(key)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: shown ? AppC.goldWash : AppC.card2,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: AppC.accent, width: 1),
              ),
              child: Text(shown ? words[mid] : '••••••', style: style.copyWith(fontWeight: FontWeight.bold)),
            ),
          ),
        ),
        TextSpan(text: ' ${words.skip(mid + 1).join(' ')}'),
      ]));
    }
    final spans = <InlineSpan>[];
    int last = 0;
    for (var i = 0; i < matches.length; i++) {
      final m = matches[i];
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      final word = m.group(0) ?? '';
      final key = '${keyPrefix}_$i';
      final shown = _revealed.contains(key);
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: GestureDetector(
          onTap: () => setState(() => shown ? _revealed.remove(key) : _revealed.add(key)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: shown ? AppC.goldWash : AppC.card2,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: AppC.accent, width: 1),
            ),
            child: Text(shown ? word : '••••', style: style.copyWith(fontWeight: FontWeight.bold)),
          ),
        ),
      ));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return Text.rich(TextSpan(style: style, children: spans));
  }

  Widget _card(DailyCAModel item) {
    final showEn = _lang != 'hi' && item.en.isNotEmpty;
    final showHi = _lang != 'en' && item.hi.isNotEmpty;
    return DepthCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _topicLabel(item.topic),
                    style: TextStyle(color: AppC.accent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.4),
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: adminSignedIn,
                  builder: (context, isAdmin, _) => isAdmin
                      ? InkWell(
                          onTap: () => _confirmDelete(item),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(Icons.delete_outline, color: AppC.red, size: 20),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showEn) _caRichText(item.id + '_en', item.en, TextStyle(color: AppC.text, fontSize: 14, height: 1.4)),
                      if (showEn && showHi)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Divider(height: 1, color: AppC.glass22),
                        ),
                      if (showHi) _caRichText(item.id + '_hi', item.hi, TextStyle(color: AppC.textSoft2, fontSize: 14, height: 1.5)),
                    ],
                  ),
                ),
                if (_picsOn) _CaThumb(item: item),
              ],
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: item.link.isEmpty ? null : () => openExternalLink(context, item.link),
              child: Text(
                'Source: ${item.source}${item.link.isEmpty ? '' : '  \u203A'}',
                style: TextStyle(color: AppC.mutedBlue, fontSize: 10.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 40,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: _days.length,
            itemBuilder: (context, i) => _chip(_dayLabel(i), i == _dayIndex, () => _selectDay(i)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chip('Both', _lang == 'both', () => setState(() => _lang = 'both')),
                _chip('\u0939\u093F\u0902\u0926\u0940', _lang == 'hi', () => setState(() => _lang = 'hi')),
                _chip('English', _lang == 'en', () => setState(() => _lang = 'en')),
                _chip('🖼️ Pictures', _picsOn, _togglePics),
                _chip('🎯 Recall', _recallMode, () => setState(() { _recallMode = !_recallMode; _revealed.clear(); })),
              ],
            ),
          ),
        ),
        if (_note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(_note!, style: TextStyle(color: AppC.mutedBlue, fontSize: 11.5)),
          ),
        Expanded(
          child: StreamBuilder<List<DailyCAModel>>(
            stream: _stream,
            builder: (context, snap) {
              Widget content;
              if (snap.hasError) {
                content = PullableMessage(child: ErrorView(error: snap.error));
              } else if (!snap.hasData) {
                content = const PullableMessage(child: LoadingView());
              } else if (snap.data!.isEmpty) {
                if (_dayIndex == 0 && !_fallbackTried) {
                  _fallbackTried = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _tryFallback();
                  });
                }
                content = const PullableMessage(
                  child: EmptyView('One-liners for this day are not available yet \u2014 please check back later.\nइस दिन के वन-लाइनर्स अभी उपलब्ध नहीं हैं \u2014 कृपया बाद में देखें।'),
                );
              } else {
                final items = snap.data!;
                final present = <String>{for (final i in items) i.topic};
                final sel = present.contains(_topic) ? _topic : 'all';
                final visible = sel == 'all' ? items : items.where((i) => i.topic == sel).toList();
                final topicKeys = kDailyCaTopics.keys.where(present.contains).toList();
                content = ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                  itemCount: visible.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _chip('All', sel == 'all', () => setState(() => _topic = 'all')),
                              for (final k in topicKeys) _chip(_topicLabel(k), sel == k, () => setState(() => _topic = k)),
                            ],
                          ),
                        ),
                      );
                    }
                    return _card(visible[index - 1]);
                  },
                );
              }
              return RefreshIndicator(onRefresh: _refresh, child: content);
            },
          ),
        ),
      ],
    );
  }
}

class _CaThumb extends StatefulWidget {
  final DailyCAModel item;
  const _CaThumb({required this.item});

  @override
  State<_CaThumb> createState() => _CaThumbState();
}

class _CaThumbState extends State<_CaThumb> {
  String _url = '';

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _CaThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id || oldWidget.item.en != widget.item.en) {
      _url = '';
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final own = widget.item.imageUrl.trim();
    if (own.startsWith('https://')) {
      if (mounted) setState(() => _url = own);
      return;
    }
    final cand = CaImageService.candidateFor(widget.item.en);
    if (cand.isEmpty) return;
    final fetched = await CaImageService.fetchThumbnail(cand);
    if (mounted && fetched.startsWith('https://')) {
      setState(() => _url = fetched);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_url.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SafeNetImage(
          url: _url,
          width: 84,
          height: 84,
          fit: BoxFit.cover,
          cacheWidth: 252,
          placeholder: (_) => Container(width: 84, height: 84, color: AppC.card2),
          error: (_) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}
