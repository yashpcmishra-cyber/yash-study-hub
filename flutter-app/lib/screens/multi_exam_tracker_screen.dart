import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';

class _TargetExam {
  final String id;
  final String name;
  final String dateIso;
  final int hrsPerDay;
  final List<Map<String, dynamic>> tasks;

  _TargetExam({required this.id, required this.name, required this.dateIso, required this.hrsPerDay, required this.tasks});

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'date': dateIso, 'hrs': hrsPerDay, 'tasks': tasks};

  static _TargetExam? fromMap(dynamic m) {
    if (m is! Map) return null;
    final id = (m['id'] ?? '').toString();
    final name = (m['name'] ?? '').toString();
    final date = (m['date'] ?? '').toString();
    if (id.isEmpty || name.isEmpty || date.isEmpty) return null;
    final rawTasks = m['tasks'] is List ? (m['tasks'] as List) : const [];
    final tasks = rawTasks
        .whereType<Map>()
        .map((e) => <String, dynamic>{'t': (e['t'] ?? '').toString(), 'd': e['d'] == true})
        .toList();
    return _TargetExam(id: id, name: name, dateIso: date, hrsPerDay: (m['hrs'] as num?)?.toInt() ?? 4, tasks: tasks);
  }
}

/// Multi-Exam Countdown Tracker + Personal Checklist (100% local SharedPreferences, 0 Firestore calls).
class MultiExamTrackerScreen extends StatefulWidget {
  const MultiExamTrackerScreen({super.key});

  @override
  State<MultiExamTrackerScreen> createState() => _MultiExamTrackerScreenState();
}

class _MultiExamTrackerScreenState extends State<MultiExamTrackerScreen> {
  static const String _prefKey = 'ysh_multi_exams_v1';
  static const List<String> _presets = ['IBPS PO', 'SBI Clerk', 'SSC CGL', 'UPSSSC', 'RRB NTPC'];
  final TextEditingController _nameCtrl = TextEditingController();
  DateTime _pickedDate = DateTime.now().add(const Duration(days: 30));
  int _hrs = 4;
  List<_TargetExam> _exams = <_TargetExam>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final list = (jsonDecode(raw) as List).map(_TargetExam.fromMap).whereType<_TargetExam>().toList();
        list.sort((a, b) => a.dateIso.compareTo(b.dateIso));
        if (mounted) setState(() => _exams = list);
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, jsonEncode(_exams.map((e) => e.toMap()).toList()));
    } catch (_) {}
  }

  String _fmtIso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final res = await showDatePicker(
      context: context,
      initialDate: _pickedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2032),
    );
    if (res != null) setState(() => _pickedDate = res);
  }

  Future<void> _addExam() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _exams.add(_TargetExam(
        id: 'ex_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        dateIso: _fmtIso(_pickedDate),
        hrsPerDay: _hrs,
        tasks: [
          {'t': 'Syllabus & pattern check', 'd': false},
          {'t': '10 Full Mock Tests target', 'd': false},
          {'t': 'Current Affairs last 6 months revision', 'd': false},
        ],
      ));
      _exams.sort((a, b) => a.dateIso.compareTo(b.dateIso));
      _nameCtrl.clear();
    });
    await _save();
  }

  Future<void> _addTask(_TargetExam ex) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppC.card,
        title: Text('Add Task / टास्क जोड़ें', style: TextStyle(color: AppC.text, fontSize: 15)),
        content: TextField(controller: ctrl, style: TextStyle(color: AppC.text), decoration: const InputDecoration(hintText: 'e.g. Revise DI shortcuts')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Add')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      setState(() => ex.tasks.add({'t': ctrl.text.trim(), 'd': false}));
      await _save();
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Scaffold(
      appBar: AppBar(title: const Text('🎯 Multi-Exam Countdown')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Add Target Exam / नया एग्ज़ाम जोड़ें', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _presets.map((p) => ActionChip(label: Text(p), onPressed: () => _nameCtrl.text = p)).toList(),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _nameCtrl,
                  style: TextStyle(color: AppC.text),
                  decoration: InputDecoration(
                    hintText: 'Exam name (e.g. IBPS PO Prelims)',
                    hintStyle: TextStyle(color: AppC.muted),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(_fmtIso(_pickedDate)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<int>(
                      value: _hrs,
                      dropdownColor: AppC.card,
                      items: [2, 3, 4, 5, 6, 8, 10].map((h) => DropdownMenuItem(value: h, child: Text('$h hrs/d', style: TextStyle(color: AppC.text)))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _hrs = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(onPressed: _addExam, child: const Text('+ Add Countdown')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_exams.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Abhi koi exam add nahi hai. Upar se apna target exam jodein.', style: TextStyle(color: AppC.muted)),
              ),
            )
          else
            ..._exams.map((ex) {
              final dt = DateTime.tryParse(ex.dateIso);
              final diff = dt == null ? null : dt.difference(today).inDays;
              final badge = diff == null ? '' : (diff > 0 ? '⏳ $diff days left' : (diff == 0 ? '🔥 Exam Today!' : '✅ ${diff.abs()}d ago'));
              final done = ex.tasks.where((x) => x['d'] == true).length;
              final pct = ex.tasks.isEmpty ? 0.0 : done / ex.tasks.length;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('🎯 ${ex.name}', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15))),
                        Text(badge, style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 12.5)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('📅 ${ex.dateIso} · Target: ${ex.hrsPerDay} hrs/day · $done/${ex.tasks.length} tasks', style: TextStyle(color: AppC.muted, fontSize: 12)),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: pct, minHeight: 6, borderRadius: BorderRadius.circular(6)),
                    const SizedBox(height: 6),
                    ...List.generate(ex.tasks.length, (i) {
                      final tk = ex.tasks[i];
                      final isDone = tk['d'] == true;
                      return InkWell(
                        onTap: () {
                          setState(() => tk['d'] = !isDone);
                          _save();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Text(isDone ? '✅' : '⬜', style: const TextStyle(fontSize: 15)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  (tk['t'] ?? '').toString(),
                                  style: TextStyle(
                                    color: isDone ? AppC.muted : AppC.text,
                                    fontSize: 13,
                                    decoration: isDone ? TextDecoration.lineThrough : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    Row(
                      children: [
                        TextButton.icon(onPressed: () => _addTask(ex), icon: const Icon(Icons.add, size: 16), label: const Text('Add Task')),
                        const Spacer(),
                        IconButton(
                          icon: Icon(Icons.delete_outline, color: AppC.red, size: 20),
                          onPressed: () async {
                            setState(() => _exams.removeWhere((x) => x.id == ex.id));
                            await _save();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
