import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'study_time_store.dart';

/// Automatic foreground study time tracker (0 Firestore reads/writes).
/// Sirf active study sections par hi time count karta hai:
/// Paid Batch Mocks & PDFs, Free MCQs, Mock Tests, Free PDFs, Daily Quiz,
/// Videos, Practice Drills, aur Current Affairs. Home / Profile / Login par paused.
class AutoTimeTracker {
  AutoTimeTracker._();
  static final AutoTimeTracker instance = AutoTimeTracker._();
  static final NavigatorObserver observer = _AutoTimeRouteObserver();

  static const _kTotalUsage = 'ysh_total_usage_sec';
  static const _kUsageByType = 'ysh_usage_by_type';

  static final ValueNotifier<int> changes = ValueNotifier<int>(0);
  static void _bump() => changes.value = changes.value + 1;

  Timer? _timer;
  bool _inForeground = true;
  bool _tabActive = false;
  String _tabCategory = 'study';
  bool _routeOverride = false;
  bool _routeActive = false;
  String _routeCategory = 'mocks';

  bool get isTracking => _inForeground && (_routeOverride ? _routeActive : _tabActive);
  String get activeCategory => _routeOverride ? _routeCategory : _tabCategory;

  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (isTracking) {
        _tick(15);
      }
    });
  }

  void setForeground(bool fg) {
    _inForeground = fg;
  }

  void setCategory(String cat) {
    if (cat == 'pdf' || cat == 'mocks' || cat == 'videos' || cat == 'study') {
      _tabCategory = cat;
    }
  }

  void setTabState({required bool active, required String category}) {
    _tabActive = active;
    if (category == 'pdf' || category == 'mocks' || category == 'videos' || category == 'study') {
      _tabCategory = category;
    }
  }

  void _setRouteState({required bool override, required bool active, String category = 'mocks'}) {
    _routeOverride = override;
    _routeActive = active;
    _routeCategory = category;
  }

  Future<void> _tick(int seconds) async {
    try {
      await StudyTimeStore.addSeconds(seconds);
      final p = await SharedPreferences.getInstance();
      final total = await totalUsageSeconds();
      await p.setInt(_kTotalUsage, total + seconds);
      final by = await usageByType();
      final cat = activeCategory;
      by[cat] = (by[cat] ?? 0) + seconds;
      await p.setString(_kUsageByType, jsonEncode(by));
      _bump();
    } catch (_) {}
  }

  static Future<int> totalUsageSeconds() async {
    try {
      final p = await SharedPreferences.getInstance();
      final life = p.getInt(_kTotalUsage) ?? 0;
      final secs = await StudyTimeStore.totalSeconds();
      return life > secs ? life : secs;
    } catch (_) {
      return 0;
    }
  }

  static Future<Map<String, int>> usageByType() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kUsageByType);
      if (raw == null || raw.isEmpty) return <String, int>{};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0));
    } catch (_) {
      return <String, int>{};
    }
  }

  static Future<int> todayUsageSeconds() async {
    try {
      final now = DateTime.now();
      final k = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      return await StudyTimeStore.secondsOn(k);
    } catch (_) {
      return 0;
    }
  }

  static String fmtUsage(int sec) {
    if (sec < 60) return '${sec}s';
    final m = sec ~/ 60;
    if (m < 60) return '$m min';
    final h = m ~/ 60;
    final rem = m % 60;
    return rem == 0 ? '${h}h' : '${h}h ${rem}m';
  }

  static String formatDuration(int sec) => fmtUsage(sec);
}

class _AutoTimeRouteObserver extends NavigatorObserver {
  static const _pdfScreens = <String>{
    'PdfViewerScreen',
    'DownloadedPdfViewerScreen',
    'PdfLibraryScreen',
    'PdfFolderScreen',
  };
  static const _videoScreens = <String>{
    'VideoPlayerScreen',
    'VideoClassesScreen',
    'VideoFolderScreen',
  };
  static const _studyScreens = <String>{
    'CurrentAffairsScreen',
    'RevisionScreen',
  };
  static const _mockAndDrillScreens = <String>{
    'MockTestAttemptScreen',
    'MockTestsScreen',
    'MockTestListScreen',
    'FreeMcqsScreen',
    'BatchDetailScreen',
    'BatchesScreen',
    'MyCourseScreen',
    'DailyQuizScreen',
    'QuizSessionScreen',
    'MiniDiScreen',
    'InequalitySyllogismScreen',
    'DescriptiveLabScreen',
    'VisualIndiaGkScreen',
    'SpeedMathScreen',
    'ExamRapidDrillScreen',
    'EnglishDrillScreen',
    'AlphabetTrainerScreen',
    'GkMatchScreen',
    'RcSpeedReaderScreen',
    'AudioRevisionScreen',
    'ReasoningDrillScreen',
    'GkFlashQuizScreen',
    'BrainWarmupScreen',
    'TypingTestScreen',
    'FlashcardsScreen',
    'VocabRevisionScreen',
    'MistakeBookScreen',
    'PocketFormulasScreen',
    'ReadyReckonerScreen',
    'SavedQuestionsScreen',
  };

  void _sync(Route<dynamic>? route) {
    if (route == null || route is PopupRoute) return;
    if (route.isFirst) {
      AutoTimeTracker.instance._setRouteState(override: false, active: false);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      String? found;
      void scan(Element el, int depth) {
        if (found != null || depth > 8) return;
        final name = el.widget.runtimeType.toString();
        if (_pdfScreens.contains(name) ||
            _videoScreens.contains(name) ||
            _studyScreens.contains(name) ||
            _mockAndDrillScreens.contains(name)) {
          found = name;
          return;
        }
        el.visitChildren((child) => scan(child, depth + 1));
      }

      final ctx = route is ModalRoute ? route.subtreeContext : null;
      if (ctx is Element) scan(ctx, 0);

      if (found == null) {
        AutoTimeTracker.instance._setRouteState(override: true, active: false);
      } else if (_pdfScreens.contains(found)) {
        AutoTimeTracker.instance._setRouteState(override: true, active: true, category: 'pdf');
      } else if (_videoScreens.contains(found)) {
        AutoTimeTracker.instance._setRouteState(override: true, active: true, category: 'videos');
      } else if (_studyScreens.contains(found)) {
        AutoTimeTracker.instance._setRouteState(override: true, active: true, category: 'study');
      } else {
        AutoTimeTracker.instance._setRouteState(override: true, active: true, category: 'mocks');
      }
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _sync(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _sync(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _sync(newRoute);
}
