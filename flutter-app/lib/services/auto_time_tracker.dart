import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'study_store.dart';
import 'study_time_store.dart';

/// Automatic foreground study time tracker (matches Web Auto Study Time Usage).
/// Tracks active app usage every 15 seconds into local SharedPreferences
/// (0 Firestore reads/writes) and categorizes by activity: pdf, mocks, videos, study.
class AutoTimeTracker {
  AutoTimeTracker._();
  static final AutoTimeTracker instance = AutoTimeTracker._();

  static const _kTotalUsage = 'ysh_total_usage_sec';
  static const _kUsageByType = 'ysh_usage_by_type';

  static final ValueNotifier<int> changes = ValueNotifier<int>(0);
  static void _bump() => changes.value = changes.value + 1;

  Timer? _timer;
  bool _inForeground = true;
  String _category = 'study'; // 'pdf' | 'mocks' | 'videos' | 'study'

  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_inForeground) {
        _tick(15);
      }
    });
  }

  void setForeground(bool fg) {
    _inForeground = fg;
  }

  void setCategory(String cat) {
    if (cat == 'pdf' || cat == 'mocks' || cat == 'videos' || cat == 'study') {
      _category = cat;
    }
  }

  Future<void> _tick(int seconds) async {
    try {
      await StudyTimeStore.addSeconds(seconds);
      final p = await SharedPreferences.getInstance();
      final total = await totalUsageSeconds();
      await p.setInt(_kTotalUsage, total + seconds);
      final by = await usageByType();
      by[_category] = (by[_category] ?? 0) + seconds;
      await p.setString(_kUsageByType, jsonEncode(by));
      _bump();
    } catch (_) {}
  }

  static Future<int> totalUsageSeconds() async {
    try {
      final p = await SharedPreferences.getInstance();
      final life = p.getInt(_kTotalUsage) ?? 0;
      final storeTotal = await StudyTimeStore.totalSeconds();
      return life > storeTotal ? life : storeTotal;
    } catch (_) {
      return 0;
    }
  }

  static Future<int> todayUsageSeconds() async {
    try {
      return await StudyTimeStore.secondsOn(StudyStore.today());
    } catch (_) {
      return 0;
    }
  }

  static Future<Map<String, int>> usageByType() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kUsageByType);
      if (raw == null || raw.isEmpty) return <String, int>{};
      final m = jsonDecode(raw);
      if (m is! Map) return <String, int>{};
      final out = <String, int>{};
      m.forEach((k, v) {
        if (v is num) out[k.toString()] = v.toInt();
      });
      return out;
    } catch (_) {
      return <String, int>{};
    }
  }

  /// Formats seconds like Web zFmtUsage: "45s", "12 min", "2.4 hrs".
  static String fmtUsage(int sec) {
    final s = sec < 0 ? 0 : sec;
    if (s < 60) return '${s}s';
    final m = s ~/ 60;
    if (m < 60) return '$m min';
    return '${(s / 3600.0).toStringAsFixed(1)} hrs';
  }
}
