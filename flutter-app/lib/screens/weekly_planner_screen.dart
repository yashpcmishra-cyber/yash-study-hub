import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';
import '../services/study_time_store.dart';

/// Weekly Planner / साप्ताहिक प्लानर (Web YSH PLUS 2 `yPlanner`).
/// Mon-Sun ya Every day tasks jodo; StudyTimer/Pomodoro ka study time apne aap
/// tasks ko tick karta hai. 0 Firestore reads / writes.
class WeeklyPlannerScreen extends StatefulWidget {
  const WeeklyPlannerScreen({super.key});

  @override
  State<WeeklyPlannerScreen> createState() => _WeeklyPlannerScreenState();
}

class _WeeklyPlannerScreenState extends State<WeeklyPlannerScreen> {
  static const String _kPref = 'ysh_weekly_plan';
  static const List<String> _wd = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  final _subCtrl = TextEditingController();
  final _minCtrl = TextEditingController();
  String _selectedDay = 'all'; // 'all' or '0'..'6'

  List<_PlanItem> _items = <_PlanItem>[];
  Map<String, int> _daySecs = <String, int>{};

  @override
  void initState() {
    super.initState();
    StudyTimeStore.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    StudyTimeStore.changes.removeListener(_load);
    _subCtrl.dispose();
    _minCtrl.dispose();
    super.dispose();
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kPref);
      final list = <_PlanItem>[];
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final e in decoded) {
            if (e is Map) {
              final id = (e['id'] ?? '').toString();
              final s = (e['s'] ?? '').toString();
              final d = (e['d'] is num) ? (e['d'] as num).toInt() : 0;
              final m = (e['m'] is num) ? (e['m'] as num).toInt() : 30;
              if (id.isNotEmpty && s.isNotEmpty && d >= 0 && d <= 6) {
                list.add(_PlanItem(id: id, day: d, subject: s, minutes: m));
              }
            }
          }
        }
      }
      final secs = await StudyTimeStore.allDaySeconds();
      if (!mounted) return;
      setState(() {
        _items = list;
        _daySecs = secs;
      });
    } catch (_) {}
  }

  Future<void> _save(List<_PlanItem> list) async {
    final trimmed = list.length > 150 ? list.sublist(0, 150) : list;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kPref, jsonEncode(trimmed.map((e) => e.toMap()).toList()));
    } catch (_) {}
    if (!mounted) return;
    setState(() => _items = trimmed);
  }

  Future<void> _add() async {
    final rawSub = _subCtrl.text.trim();
    if (rawSub.isEmpty) return;
    final sub = rawSub.length > 40 ? rawSub.substring(0, 40) : rawSub;
    final parsed = int.tryParse(_minCtrl.text.trim()) ?? 30;
    final mins = parsed.clamp(5, 600).toInt();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final days = _selectedDay == 'all'
        ? <int>[0, 1, 2, 3, 4, 5, 6]
        : <int>[int.tryParse(_selectedDay) ?? 0];
    final next = List<_PlanItem>.from(_items);
    for (final d in days) {
      next.add(_PlanItem(id: '${nowMs}_$d', day: d, subject: sub, minutes: mins));
    }
    _subCtrl.clear();
    _minCtrl.clear();
    FocusScope.of(context).unfocus();
    await _save(next);
  }

  Future<void> _delete(String id) async {
    final next = _items.where((x) => x.id != id).toList();
    await _save(next);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayWd = now.weekday - 1; // 0 = Mon .. 6 = Sun
    int totalStudiedMin = 0;
    int totalPlannedMin = 0;

    final dayWidgets = <Widget>[];
    for (var i = 0; i < 7; i++) {
      final dt = DateTime(now.year, now.month, now.day - todayWd + i);
      final studiedMin = ((_daySecs[_dayKey(dt)] ?? 0) / 60.0).round();
      final tasks = _items.where((x) => x.day == i).toList();
      final plannedMin = tasks.fold<int>(0, (a, x) => a + x.minutes);
      totalStudiedMin += studiedMin;
      totalPlannedMin += plannedMin;

      int rem = studiedMin;
      final isToday = i == todayWd;
      dayWidgets.add(
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppC.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isToday ? AppC.gold : AppC.line, width: isToday ? 1.8 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '${_wd[i]}${isToday ? ' · Today / आज' : ''}',
                    style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const Spacer(),
                  Text(
                    '$studiedMin${plannedMin > 0 ? ' / $plannedMin' : ''} min',
                    style: TextStyle(color: AppC.muted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (tasks.isEmpty)
                Text('—', style: TextStyle(color: AppC.muted, fontSize: 12))
              else
                for (final t in tasks)
                  Builder(
                    builder: (_) {
                      final done = rem >= t.minutes;
                      if (done) rem -= t.minutes;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Text(done ? '✅' : '⬜', style: const TextStyle(fontSize: 15)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${t.subject} · ${t.minutes} min',
                                style: TextStyle(color: AppC.text, fontSize: 13),
                              ),
                            ),
                            InkWell(
                              onTap: () => _delete(t.id),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(Icons.close, size: 18, color: AppC.muted),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Weekly Planner / प्लानर')),
      body: ListView(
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
                Text('Add task / टास्क जोड़ें', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14.5)),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _selectedDay,
                  dropdownColor: AppC.card,
                  style: TextStyle(color: AppC.text),
                  decoration: const InputDecoration(
                    labelText: 'Day / दिन',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(value: 'all', child: Text('Every day / रोज़')),
                    for (var i = 0; i < 7; i++) DropdownMenuItem(value: '$i', child: Text(_wd[i])),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedDay = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _subCtrl,
                  maxLength: 40,
                  style: TextStyle(color: AppC.text),
                  decoration: const InputDecoration(
                    labelText: 'Subject / विषय (e.g. Maths)',
                    border: OutlineInputBorder(),
                    isDense: true,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _minCtrl,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: AppC.text),
                  decoration: const InputDecoration(
                    labelText: 'Minutes / मिनट (5–600, e.g. 60)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _add,
                    child: const Text('Add / जोड़ें'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppC.card2,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  'This week: $totalStudiedMin min studied${totalPlannedMin > 0 ? ' of $totalPlannedMin planned' : ''}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
                const SizedBox(height: 4),
                Text(
                  'Timer/Pomodoro ka study time apne aap tick karta hai (din ke total se, upar se neeche).\nटाइमर का समय अपने आप टिक करता है।',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppC.muted, fontSize: 11.5, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...dayWidgets,
        ],
      ),
    );
  }
}

class _PlanItem {
  final String id;
  final int day; // 0..6
  final String subject;
  final int minutes;

  const _PlanItem({required this.id, required this.day, required this.subject, required this.minutes});

  Map<String, dynamic> toMap() => <String, dynamic>{'id': id, 'd': day, 's': subject, 'm': minutes};
}
