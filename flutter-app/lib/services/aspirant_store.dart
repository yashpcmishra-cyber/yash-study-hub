import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'study_store.dart';
import 'xp_store.dart';

/// Shared list of Target / Dream Exams (matches Web Z_DREAM_LIST).
const List<String> kDreamExamList = <String>[
  'SBI PO/Clerk',
  'IBPS PO/Clerk',
  'RRB PO/Clerk',
  'RBI PO/Clerk',
  'Insurance PO/Clerk',
  'SSC CGL/CHSL',
  'RRB NTPC/GroupC/GroupD/Station Master',
  'UPSSSC',
];

class ChallengePreset {
  final String id;
  final String title;
  final String sub;
  final int target;
  const ChallengePreset({
    required this.id,
    required this.title,
    required this.sub,
    required this.target,
  });
}

const List<ChallengePreset> kChallengePresets = <ChallengePreset>[
  ChallengePreset(
    id: 'q50',
    title: '7 Days × 50 Questions',
    sub: 'Roz kam se kam 50 Qs practice karein',
    target: 7,
  ),
  ChallengePreset(
    id: 'm60',
    title: '7 Days × 60 Min Study',
    sub: 'Roz 1 ghanta focus timer/study',
    target: 7,
  ),
  ChallengePreset(
    id: 'mk5',
    title: '5 Mock Tests in 7 Days',
    sub: 'Is hafte 5 full/sectional mocks',
    target: 5,
  ),
];

class ActiveChallenge {
  final String id;
  final String title;
  final String sub;
  final int target;
  final Map<String, bool> days;
  final String started;

  const ActiveChallenge({
    required this.id,
    required this.title,
    required this.sub,
    required this.target,
    required this.days,
    required this.started,
  });

  int get completedCount => days.values.where((v) => v).length;
  bool get isCompleted => completedCount >= target;
  bool isDoneOn(String dayKey) => days[dayKey] == true;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'title': title,
        'sub': sub,
        'target': target,
        'days': days,
        'started': started,
      };

  static ActiveChallenge? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    final id = (raw['id'] ?? '').toString();
    final title = (raw['title'] ?? '').toString();
    if (id.isEmpty || title.isEmpty) return null;
    final daysMap = <String, bool>{};
    if (raw['days'] is Map) {
      (raw['days'] as Map).forEach((k, v) {
        if (v == true) daysMap[k.toString()] = true;
      });
    }
    return ActiveChallenge(
      id: id,
      title: title,
      sub: (raw['sub'] ?? '').toString(),
      target: ((raw['target'] as num?)?.toInt() ?? 7).clamp(1, 30),
      days: daysMap,
      started: (raw['started'] ?? '').toString(),
    );
  }
}

class TrophyRecord {
  final String id;
  final String title;
  final String started;
  final String won;

  const TrophyRecord({
    required this.id,
    required this.title,
    required this.started,
    required this.won,
  });

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'title': title,
        'started': started,
        'won': won,
      };

  static TrophyRecord? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    final title = (raw['title'] ?? '').toString();
    if (title.isEmpty) return null;
    return TrophyRecord(
      id: (raw['id'] ?? '').toString(),
      title: title,
      started: (raw['started'] ?? '').toString(),
      won: (raw['won'] ?? '').toString(),
    );
  }
}

/// Local store for Dream Exam, Aspirant ID metadata, Welcome Modal flag,
/// and 7-Day Personal Challenge & Trophies (0 Firestore reads/writes).
class AspirantStore {
  AspirantStore._();

  static const _kDreamExam = 'ysh_dream_exam';
  static const _kJoinedAt = 'ysh_joined_at';
  static const _kMemberCode = 'ysh_member_code';
  static const _kWelcomed = 'ysh_welcomed_v1';
  static const _kChallenge = 'ysh_challenge7';
  static const _kTrophies = 'ysh_trophies';

  static final ValueNotifier<int> changes = ValueNotifier<int>(0);
  static void _bump() => changes.value = changes.value + 1;

  static const _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static Future<String> getDreamExam() async {
    try {
      final p = await SharedPreferences.getInstance();
      return (p.getString(_kDreamExam) ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  static Future<void> setDreamExam(String exam) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kDreamExam, exam.trim());
      _bump();
    } catch (_) {}
  }

  static Future<String> getOrCreateJoinedAt() async {
    try {
      final p = await SharedPreferences.getInstance();
      var j = (p.getString(_kJoinedAt) ?? '').trim();
      if (j.isEmpty) {
        final now = DateTime.now();
        j = '${_months[now.month - 1]} ${now.year}';
        await p.setString(_kJoinedAt, j);
      }
      return j;
    } catch (_) {
      final now = DateTime.now();
      return '${_months[now.month - 1]} ${now.year}';
    }
  }

  static Future<String> getOrCreateMemberCode() async {
    try {
      final p = await SharedPreferences.getInstance();
      var c = (p.getString(_kMemberCode) ?? '').trim();
      if (c.isEmpty) {
        final num = 1000 + Random().nextInt(9000);
        c = 'YSH-${DateTime.now().year}-$num';
        await p.setString(_kMemberCode, c);
      }
      return c;
    } catch (_) {
      return 'YSH-${DateTime.now().year}-1001';
    }
  }

  static Future<bool> isWelcomed() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getBool(_kWelcomed) == true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> completeWelcome(String dreamExam) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (dreamExam.trim().isNotEmpty) {
        await p.setString(_kDreamExam, dreamExam.trim());
      }
      await p.setBool(_kWelcomed, true);
      await getOrCreateJoinedAt();
      await getOrCreateMemberCode();
      await XpStore.add(20);
      _bump();
    } catch (_) {}
  }

  // ---- 7-Day Personal Challenge & Trophy Room ----

  static Future<ActiveChallenge?> getChallenge() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kChallenge);
      if (raw == null || raw.isEmpty) return null;
      return ActiveChallenge.fromMap(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  static Future<void> startChallenge(ChallengePreset preset) async {
    try {
      final p = await SharedPreferences.getInstance();
      final c = ActiveChallenge(
        id: preset.id,
        title: preset.title,
        sub: preset.sub,
        target: preset.target,
        days: <String, bool>{},
        started: StudyStore.today(),
      );
      await p.setString(_kChallenge, jsonEncode(c.toMap()));
      _bump();
    } catch (_) {}
  }

  static Future<void> clearChallenge() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kChallenge);
      _bump();
    } catch (_) {}
  }

  /// Checks in today. Returns true if the challenge just completed & unlocked a trophy.
  static Future<bool> checkInToday() async {
    try {
      final c = await getChallenge();
      if (c == null) return false;
      final td = StudyStore.today();
      if (c.isDoneOn(td)) return false;
      final updatedDays = Map<String, bool>.from(c.days)..[td] = true;
      final updated = ActiveChallenge(
        id: c.id,
        title: c.title,
        sub: c.sub,
        target: c.target,
        days: updatedDays,
        started: c.started,
      );
      final p = await SharedPreferences.getInstance();
      await p.setString(_kChallenge, jsonEncode(updated.toMap()));
      var unlocked = false;
      if (updated.completedCount >= updated.target) {
        final trophies = await getTrophies();
        final exists = trophies.any((x) => x.started == updated.started && x.id == updated.id);
        if (!exists) {
          trophies.insert(
            0,
            TrophyRecord(
              id: updated.id,
              title: updated.title,
              started: updated.started,
              won: td,
            ),
          );
          final trimmed = trophies.take(30).map((e) => e.toMap()).toList();
          await p.setString(_kTrophies, jsonEncode(trimmed));
          await XpStore.add(50);
          unlocked = true;
        }
      }
      _bump();
      return unlocked;
    } catch (_) {
      return false;
    }
  }

  static Future<List<TrophyRecord>> getTrophies() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kTrophies);
      if (raw == null || raw.isEmpty) return <TrophyRecord>[];
      final list = jsonDecode(raw);
      if (list is! List) return <TrophyRecord>[];
      return list.map(TrophyRecord.fromMap).whereType<TrophyRecord>().toList();
    } catch (_) {
      return <TrophyRecord>[];
    }
  }
}
