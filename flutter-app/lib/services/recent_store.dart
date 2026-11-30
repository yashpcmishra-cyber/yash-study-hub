import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Continue Studying / हाल ही में देखा" — student ne jo aakhri 5 Videos, PDFs ya Mock Tests
/// khole the unhe phone me save karta hai (0 Firestore reads / writes).
class RecentItem {
  final String kind; // 'video' | 'pdf' | 'mock'
  final String emoji;
  final String title;
  final String urlOrId;
  final String extraUrl; // PDF originalUrl ya empty
  final int atMs;

  const RecentItem({
    required this.kind,
    required this.emoji,
    required this.title,
    required this.urlOrId,
    this.extraUrl = '',
    required this.atMs,
  });

  Map<String, dynamic> toMap() => <String, dynamic>{
        'k': kind,
        'e': emoji,
        't': title,
        'u': urlOrId,
        'x': extraUrl,
        'at': atMs,
      };

  static RecentItem? fromMap(dynamic m) {
    if (m is! Map) return null;
    final k = (m['k'] ?? '').toString();
    final t = (m['t'] ?? '').toString();
    final u = (m['u'] ?? '').toString();
    if (k.isEmpty || t.isEmpty || u.isEmpty) return null;
    return RecentItem(
      kind: k,
      emoji: (m['e'] ?? '📖').toString(),
      title: t,
      urlOrId: u,
      extraUrl: (m['x'] ?? '').toString(),
      atMs: (m['at'] is num) ? (m['at'] as num).toInt() : 0,
    );
  }
}

class RecentStore {
  RecentStore._();

  static const String _kPref = 'ysh_recent_items';
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static Future<List<RecentItem>> all() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kPref);
      if (raw == null || raw.isEmpty) return const <RecentItem>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <RecentItem>[];
      final out = <RecentItem>[];
      for (final e in decoded) {
        final it = RecentItem.fromMap(e);
        if (it != null) out.add(it);
      }
      return out;
    } catch (_) {
      return const <RecentItem>[];
    }
  }

  static Future<void> record({
    required String kind,
    required String emoji,
    required String title,
    required String urlOrId,
    String extraUrl = '',
  }) async {
    final cleanTitle = title.trim();
    final cleanUrl = urlOrId.trim();
    if (cleanTitle.isEmpty || cleanUrl.isEmpty) return;
    try {
      final list = List<RecentItem>.from(await all());
      list.removeWhere((x) => x.kind == kind && x.urlOrId == cleanUrl);
      list.insert(
        0,
        RecentItem(
          kind: kind,
          emoji: emoji,
          title: cleanTitle.length > 48 ? cleanTitle.substring(0, 48) : cleanTitle,
          urlOrId: cleanUrl,
          extraUrl: extraUrl,
          atMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      final trimmed = list.length > 5 ? list.sublist(0, 5) : list;
      final p = await SharedPreferences.getInstance();
      await p.setString(_kPref, jsonEncode(trimmed.map((e) => e.toMap()).toList()));
      changes.value++;
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kPref);
      changes.value++;
    } catch (_) {}
  }
}
