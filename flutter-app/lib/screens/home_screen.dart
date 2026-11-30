import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_globals.dart';
import '../services/content_seen_store.dart';
import '../services/app_monitor.dart';
import '../services/exam_topics.dart';
import '../services/remote_flags.dart';
import '../services/firestore_service.dart';
import '../services/queries_service.dart';
import '../services/query_seen_store.dart';
import '../services/study_store.dart';
import '../models/models.dart';
import '../models/query_model.dart';
import '../utils/open_link.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/depth_card.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/net_image.dart';
import '../widgets/study_corner_card.dart';
import '../widgets/daily_gyan_card.dart';
import 'home_grids_hub_screen.dart';
import '../widgets/downloads_card.dart';
import 'pdf_library_screen.dart';
import 'free_mcqs_screen.dart';
import 'video_classes_screen.dart';
import 'ysh_tools_hub_screen.dart';
import 'current_affairs_screen.dart';
import 'batches_screen.dart';
import 'mock_tests_screen.dart';
import 'batch_detail_screen.dart';
import 'my_course_screen.dart';
import 'queries_screen.dart';
import 'daily_quiz_screen.dart';
import 'revision_screen.dart';
import '../services/revision_store.dart';
import 'progress_screen.dart';
import 'notifications_screen.dart';
import 'admin/admin_login_screen.dart';
import 'profile/profile_screen.dart';
import '../app_colors.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;
  final GlobalKey _contentKey = GlobalKey(); // rotate par tab ka state bana rahe
  final _fs = FirestoreService();

  // The data streams are created ONCE (not on every rebuild), so Firestore
  // is not re-subscribed again and again. Pull-to-refresh recreates them.
  late Stream<AppConfigModel> _cfgStream;
  late Stream<List<BannerModel>> _bannersStream;
  late Stream<List<VideoModel>> _latestVideosStream;
  // FEWER READS: this fallback list is created only when the Home strip really needs it
  // (appConfig/latestVideos empty). Before, it was downloaded (up to 50 docs) on every Home open.
  Stream<List<VideoModel>>? _fallbackVideosStreamCache;
  Stream<List<VideoModel>> get _fallbackVideosStream => _fallbackVideosStreamCache ??= _fs.streamAutoFetchedVideos(cache: true);
  late Stream<List<QueryModel>> _myQueriesStream; // for the red dot on the Queries tile
  Set<String> _seenReplies = <String>{};
  late Stream<ContentUpdates> _updatesStream; // red dots on Mock / PDF / Video / Batches tiles
  late Stream<DateTime> _notifTimeStream; // red dot on the bell
  ContentUpdates? _updates; // latest values (null until loaded from Firebase)
  String _studentName = ''; // for the "Hello! Welcome ..." line
  bool _quizDoneToday = false; // red dot on the Daily Quiz tile until today's quiz is played

  void _initStreams({bool force = false}) {
    _cfgStream = _fs.streamAppConfig();
    _bannersStream = _fs.streamBanners(cache: true, force: force);
    _latestVideosStream = _fs.streamLatestVideos();
    _fallbackVideosStreamCache = null; // created lazily, see _fallbackVideosStream
    _updatesStream = _fs.streamContentUpdates();
    _notifTimeStream = _fs.streamLatestNotificationTime();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    _myQueriesStream = uid == null ? const Stream<List<QueryModel>>.empty() : QueriesService().streamMine(uid);
  }

  // Student's name for the greeting: saved on this phone at login (instant),
  // else read once from the student's profile.
  Future<void> _loadStudentName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var name = (prefs.getString('student_name') ?? '').trim();
      if (name.isEmpty) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) name = ((await _fs.getStudentProfile(uid))?.name ?? '').trim();
      }
      if (mounted && name != _studentName) setState(() => _studentName = name);
    } catch (_) {
      // no name -> the greeting line is simply not shown
    }
  }

  // Home banner linked to a paid batch -> open that batch (its payment page
  // for students without access, its content for students who have it).
  Future<void> _openBatchFromBanner(String batchId) async {
    try {
      final batch = await _fs.getBatch(batchId);
      if (!mounted) return;
      if (batch == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This batch is not available right now. / यह बैच अभी उपलब्ध नहीं है।')));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => BatchDetailScreen(batch: batch)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open. Check your internet and try again. / खुल नहीं सका। इंटरनेट जाँचकर दोबारा कोशिश करें।')));
    }
  }

  Future<void> _loadQuizDone() async {
    try {
      final q = await StudyStore.quizDone();
      final done = q != null && q.day == StudyStore.today();
      if (mounted && done != _quizDoneToday) setState(() => _quizDoneToday = done);
    } catch (_) {
      // red dot simply stays as it was
    }
  }

  Future<void> _loadSeen() async {
    final seen = await QuerySeenStore.load();
    if (mounted) setState(() => _seenReplies = seen);
  }

  @override
  void initState() {
    super.initState();
    _initStreams();
    _loadSeen();
    ContentSeenStore.seen.addListener(_onSeenChanged);
    ContentSeenStore.load();
    // Remote Config badle (feature on/off) to tiles dobara bane.
    RemoteFlags.changes.addListener(_onSeenChanged);
    // Jisne abhi tak exam nahi chuna usse ek baar poochho (notifications ke liye).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ExamTopics.askIfNeeded(context);
    });
    _loadStudentName();
    _loadQuizDone();
    final pingUid = FirebaseAuth.instance.currentUser?.uid;
    if (pingUid != null) _fs.pingAppActive(pingUid); // Admin > Stats: "opened today" (once a day)
    WidgetsBinding.instance.addObserver(this);
    StudyStore.changes.addListener(_loadQuizDone);
    // App was opened by tapping a push notification -> go straight to the
    // Notifications screen.
    if (openNotificationsOnStart) {
      openNotificationsOnStart = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ContentSeenStore.seen.removeListener(_onSeenChanged);
    RemoteFlags.changes.removeListener(_onSeenChanged);
    StudyStore.changes.removeListener(_loadQuizDone);
    super.dispose();
  }

  // App left open overnight: when it comes back to the front on a NEW day, count that day too.
  // pingAppActive remembers the last ping on the phone, so same-day calls cost nothing
  // (no network, no write).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) _fs.pingAppActive(uid);
  }

  // The saved "seen" times changed (a screen was opened) -> redraw the dots.
  void _onSeenChanged() {
    if (mounted) setState(() {});
  }

  // Student opened a Home tile: everything up to now counts as seen.
  void _seenGrid(String key) {
    final u = _updates;
    if (u == null) return; // not loaded yet - nothing to clear
    ContentSeenStore.markSeen(key, u.forKey(key));
  }

  // Bottom/side menu: opening Videos or PDF tab also marks it as seen.
  void _goTab(int i) {
    if (i == 1) _seenGrid('videos');
    if (i == 2) _seenGrid('pdfs');
    setState(() => _tab = i);
    // Analytics: bottom tabs bhi 'screens' ki ginti mein aate hain.
    const tabNames = ['HomeTab', 'VideosTab', 'PdfLibraryTab', 'CurrentAffairsTab', 'ProfileTab'];
    if (i >= 0 && i < tabNames.length) AppMonitor.screen(tabNames[i]);
  }

  // The app logo at the top-left of the header doubles as the hidden Admin
  // Login entry point: a long-press opens it. Nothing about it looks
  // tappable, so students never stumble onto it by accident.
  void _openAdminLogin(BuildContext context) {
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminLoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context).size;
    final landscape = mq.width > mq.height;
    final screens = [
      _buildHomeBody(),
      const VideoClassesScreen(),
      const PdfLibraryScreen(),
      const CurrentAffairsScreen(),
      const ProfileScreen(),
    ];

    // Back button: from News / PDFs / C.Affairs it goes back to the Home tab
    // first (instead of closing the whole app); from Home it closes the app.
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) setState(() => _tab = 0);
      },
      child: Scaffold(
        // Landscape: menu left side me (zyada height milti hai).
        // Portrait: menu pehle jaisa neeche.
        body: Row(
          children: [
            if (landscape)
              YshSideNav(
                currentIndex: _tab,
                onTap: _goTab,
              ),
            Expanded(child: KeyedSubtree(key: _contentKey, child: SafeArea(child: screens[_tab]))),
          ],
        ),
        bottomNavigationBar: landscape
            ? null
            : YshBottomNav(
                currentIndex: _tab,
                onTap: _goTab,
              ),
      ),
    );
  }

  Widget _sectionHeader(String title, {String? actionLabel, VoidCallback? onAction}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15)),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel, style: TextStyle(color: AppC.accent)),
            ),
        ],
      ),
    );
  }

  Widget _stripMessage(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Center(
        child: Text(message, style: TextStyle(color: AppC.muted, fontSize: 12), textAlign: TextAlign.center),
      ),
    );
  }

  Widget _buildHomeBody() {
    return StreamBuilder<ContentUpdates>(
      stream: _updatesStream,
      builder: (context, updSnap) {
        final upd = updSnap.data; // null until the first value arrives
        _updates = upd;
        return _buildHomeBodyWith(upd);
      },
    );
  }

  Widget _buildHomeBodyWith(ContentUpdates? upd) {
    return StreamBuilder<AppConfigModel>(
      stream: _cfgStream,
      builder: (context, cfgSnap) {
        final cfg = cfgSnap.data ?? const AppConfigModel();
        return StreamBuilder<List<BannerModel>>(
          stream: _bannersStream,
          builder: (context, bannerSnap) {
            final banners = bannerSnap.data ?? <BannerModel>[];
            return LayoutBuilder(
              builder: (context, box) {
                // Grid cells shrink/grow with the screen so that header +
                // banner + 3x2 grid + social card all fit WITHOUT scrolling.
                const sidePad = 14.0, gap = 10.0;
                final cellW = (box.maxWidth - sidePad * 2 - gap * 2) / 3;
                final headerH = 74.0 + (_studentName.isEmpty ? 0 : 30); // logo row (+ greeting line)
                const socialH = 64.0 + 10; // social card + its top gap
                final bannerH = banners.isEmpty ? 0.0 : (box.maxWidth - sidePad * 2) * 9 / 16 + 14 + 14; // image + dots + gaps
                final free = box.maxHeight - headerH - bannerH - socialH - 14 /* grid top gap */ - gap - 8 /* bottom */;
                final cellH = (free / 3).clamp(72.0, 96.0).toDouble(); // chhote blocks (3 rows)

                final isLight = AppTheme.effectiveLight;
                // Header (logo, naam, theme switch, bell). Dark: list ke saath scroll hota hai.
                // Light: upar navy patti ban kar fixed rehta hai.
                final Widget header = Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            // Long-press = hidden Admin Login (see _openAdminLogin).
                            GestureDetector(
                              onLongPress: () => _openAdminLogin(context),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(13),
                                child: Container(
                                  width: 46,
                                  height: 46,
                                  color: Colors.white,
                                  child: cfg.logoUrl != null
                                      ? Image.network(cfg.logoUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Image.asset('assets/logo.png', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Text('🎓', style: TextStyle(fontSize: 24)))))
                                      : Image.asset('assets/logo.png', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Text('🎓', style: TextStyle(fontSize: 24)))),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(cfg.appName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                  Text(cfg.tagline, style: const TextStyle(color: Color(0xFFFFFF29), fontSize: 11, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                            // Theme switch (Dark <-> Light) - bell ke bagal me.
                            if (AppTheme.enabled)
                              IconButton(
                                tooltip: AppTheme.isLight ? 'Dark theme' : 'Light theme',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  AppTheme.isLight ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                                  color: const Color(0xFFFFFF29),
                                  size: 24,
                                ),
                                onPressed: () => AppTheme.toggle(),
                              ),
                            StreamBuilder<DateTime>(
                              stream: _notifTimeStream,
                              builder: (context, nSnap) {
                                final latest = nSnap.data;
                                // Red dot = a notification (from the last 24 h, which is
                                // what the Notifications screen lists) not opened yet.
                                final hasNew = latest != null &&
                                    ContentSeenStore.unread('notif', latest) &&
                                    DateTime.now().difference(latest) < const Duration(days: 1);
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    IconButton(
                                      icon: const Text('🔔', style: TextStyle(fontSize: 22)),
                                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                                    ),
                                    if (hasNew)
                                      Positioned(
                                        top: 7,
                                        right: 7,
                                        child: IgnorePointer(
                                          child: Container(
                                            width: 13,
                                            height: 13,
                                            decoration: BoxDecoration(
                                              color: Colors.red,
                                              shape: BoxShape.circle,
                                              border: Border.all(color: AppTheme.isLight ? AppC.navy : AppC.coal, width: 2),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      );

                final Widget homeList = RefreshIndicator(
                  onRefresh: () async {
                    setState(() => _initStreams(force: true));
                    await Future<void>.delayed(const Duration(milliseconds: 600));
                  },
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 16),
                    children: [
                      if (!isLight) header,

                      // Greeting (between logo/title row and the banner)
                      if (_studentName.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: 'Hello! Welcome ', style: TextStyle(color: AppC.text70, fontWeight: FontWeight.w500)),
                                TextSpan(text: _studentName, style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14.5),
                          ),
                        ),

                      // Banner carousel (16:9, auto-scroll) — admin-managed.
                      if (banners.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
                          child: BannerCarousel(banners: banners, onOpenBatch: _openBatchFromBanner),
                        ),

                      // 3 x 2 quick access grid
                      Padding(
                        padding: const EdgeInsets.fromLTRB(sidePad, 14, sidePad, 0),
                        child: GridView.count(
                          crossAxisCount: 3,
                          clipBehavior: Clip.none, // taaki bahar ka glow kate nahi
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: gap,
                          mainAxisSpacing: gap,
                          childAspectRatio: cellW / cellH,
                          children: [
                            if (RemoteFlags.on('feature_mock_tests'))
                            _quickAccessCard(
                              '📝',
                              'Mock Tests',
                              () {
                                _seenGrid('mocks');
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MockTestsScreen()));
                              },
                              dot: ContentSeenStore.unread('mocks', upd?.mocks),
                            ),
                            if (RemoteFlags.on('feature_pdf_library'))
                            _quickAccessCard(
                              '📚',
                              'PDF Library',
                              () => _goTab(2),
                              dot: ContentSeenStore.unread('pdfs', upd?.pdfs),
                            ),
                            if (RemoteFlags.on('feature_free_mcqs'))
                            _quickAccessCard(
                              '\u{2705}',
                              'Free MCQs',
                              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FreeMcqsScreen())),
                            ),
                            if (RemoteFlags.on('feature_batches'))
                            _quickAccessCard(
                              '🎓',
                              'Paid Batches',
                              () {
                                _seenGrid('batches');
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BatchesScreen()));
                              },
                              dot: ContentSeenStore.unread('batches', upd?.batches),
                            ),
                            _quickAccessCard('📖', 'My Course', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyCourseScreen()))),
                            StreamBuilder<List<QueryModel>>(
                              stream: _myQueriesStream,
                              builder: (context, qSnap) => _quickAccessCard(
                                '💬',
                                'Queries',
                                () async {
                                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QueriesScreen()));
                                  _loadSeen(); // the student has now seen the replies
                                },
                                dot: QuerySeenStore.hasUnread(qSnap.data ?? const <QueryModel>[], _seenReplies),
                              ),
                            ),
                            if (RemoteFlags.on('feature_daily_quiz'))
                            _quickAccessCard(
                              '\u{1F9E0}',
                              'Daily Quiz',
                              () async {
                                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DailyQuizScreen()));
                                _loadQuizDone();
                              },
                              dot: !_quizDoneToday,
                            ),
                            ValueListenableBuilder<int>(
                              valueListenable: StudyStore.changes,
                              builder: (context, _, __) => FutureBuilder<int>(
                                future: RevisionStore.dueCount(),
                                builder: (context, dueSnap) => _quickAccessCard(
                                  '\u{1F501}',
                                  'Smart Revision',
                                  () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RevisionScreen())),
                                  dot: (dueSnap.data ?? 0) > 0,
                                ),
                              ),
                            ),
                            _quickAccessCard('\u{1F4CA}', 'Progress', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProgressScreen()))),
                          ],
                        ),
                      ),

                      // Downloads / मेरे डाउनलोड्स - App me download ki gayi PDFs (Web jaisa)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(sidePad, 18, sidePad, 0),
                        child: DownloadsHomeCard(onOpenLibrary: () => _goTab(2)),
                      ),

                      // Web YSH PLUS More Tools hub card
                      Padding(
                        padding: const EdgeInsets.fromLTRB(sidePad, 12, sidePad, 0),
                        child: DepthCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const YshToolsHubScreen()),
                          ),
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppC.navy,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text('🧰', style: TextStyle(fontSize: 22)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'More Tools / और टूल्स',
                                        style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Analytics, Planner, Pomodoro, Mistake Book…',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: AppC.muted, fontSize: 11.5),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chevron_right, color: AppC.muted),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Social banner — auto-rotates between Telegram/WhatsApp/YouTube/Instagram/Facebook every 3s
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0), // Downloads card se gap
                        child: _SocialRotator(cfg: cfg),
                      ),

                      // Study Corner: 7-day streak, exam countdown, daily goal
                      // (all data lives on the phone).
                      const Padding(
                        padding: EdgeInsets.fromLTRB(sidePad, 16, sidePad, 0),
                        child: StudyCornerCard(),
                      ),

                      // Study Tools, Smart Study, Exam Boost, More Tools, Word of the Day and
                      // YouTube Videos - in the order set in Admin > Branding > Home sections order.
                      ..._orderedSections(cfg),
                    ],
                  ),
                );
                if (!isLight) return homeList;
                return Column(
                  children: [
                    Container(width: double.infinity, color: AppC.appBar, child: header),
                    Expanded(child: homeList),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  // The Home sections under the social banner, in the exact order set in
  // Admin > Branding > Home sections order (Smart Study, Study Tools,
  // Word of the Day, YouTube Videos).
  List<Widget> _orderedSections(AppConfigModel cfg) {
    const sidePad = 14.0;
    Widget card(Widget w) => Padding(padding: const EdgeInsets.fromLTRB(sidePad, 12, sidePad, 0), child: w);
    bool isGrid(String k) => k == 'smart_study' || k == 'study_tools';
    final ord = cfg.homeOrder;
    final out = <Widget>[];
    for (var i = 0; i < ord.length; i++) {
      final id = ord[i];
      if (isGrid(id) && i + 1 < ord.length && isGrid(ord[i + 1])) {
        out.add(card(Row(
          children: [
            Expanded(child: _gridHubTile(id)),
            const SizedBox(width: 10),
            Expanded(child: _gridHubTile(ord[i + 1])),
          ],
        )));
        i++;
      } else if (isGrid(id)) {
        out.add(card(_gridHubTile(id)));
      } else if (id == 'daily_gyan') {
        out.add(card(const DailyGyanCard()));
      } else if (id == 'youtube') {
        out.addAll(_youtubeSection(cfg));
      }
    }
    return out;
  }

  Widget _gridHubTile(String id) {
    final isSmart = id == 'smart_study';
    final emoji = isSmart ? '🚀' : '🛠️';
    final title = isSmart ? 'Smart Study' : 'Study Tools';
    final sub = isSmart ? 'Plan, Maths, Syllabus, GK, Drill…' : 'Timer, Badges, Notes, Calculators…';
    return DepthCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => isSmart ? const SmartStudyHubScreen() : const StudyToolsHubScreen(),
        ),
      ),
      margin: EdgeInsets.zero,
      pressScale: 0.95,
      pressBrighten: 0.06,
      color: AppC.tile,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 24)),
                const Spacer(),
                Icon(Icons.chevron_right, color: AppC.muted, size: 18),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
            const SizedBox(height: 3),
            Text(
              sub,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppC.muted, fontSize: 11, height: 1.3),
            ),
          ],
        ),
      ),
    );
  }

  // YouTube auto-fetch section (header + horizontal video strip).
  List<Widget> _youtubeSection(AppConfigModel cfg) {
    return [
      _sectionHeader(
        'YouTube Videos',
        actionLabel: 'Channel',
        onAction: () => openExternalLink(context, cfg.youtubeUrl),
      ),
      SizedBox(
        height: 130,
        child: StreamBuilder<List<VideoModel>>(
          stream: _latestVideosStream,
          builder: (context, latestSnap) {
            final latest = latestSnap.data ?? <VideoModel>[];
            if (latest.isNotEmpty) return _videoStrip(context, latest);
            return StreamBuilder<List<VideoModel>>(
              stream: _fallbackVideosStream,
              builder: (context, snap) {
                if (snap.hasError) return _stripMessage('Could not load videos.');
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final videos = snap.data!;
                if (videos.isEmpty) return _stripMessage('New videos will show up here.');
                return _videoStrip(context, videos);
              },
            );
          },
        ),
      ),
    ];
  }

  Widget _videoStrip(BuildContext context, List<VideoModel> videos) {
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      itemCount: videos.length,
      itemBuilder: (context, i) {
        final v = videos[i];
        return DepthCard(
          onTap: () => openExternalLink(context, v.youtubeLink),
          margin: const EdgeInsets.only(right: 10),
          pressScale: 0.93,
          pressBrighten: 0.08,
          child: SizedBox(
            width: 140,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                v.thumbUrl != null && v.thumbUrl!.isNotEmpty
                    ? SafeNetImage(
                        url: v.thumbUrl!,
                        height: 78,
                        width: 140,
                        fit: BoxFit.cover,
                        cacheWidth: 420,
                        placeholder: (context) => Container(height: 78, width: 140, color: AppC.soft, alignment: Alignment.center, child: const Text('▶️', style: TextStyle(fontSize: 26))),
                        error: (context) => Container(height: 78, width: 140, color: AppC.soft, alignment: Alignment.center, child: const Text('▶️', style: TextStyle(fontSize: 26))),
                      )
                    : Container(height: 78, color: AppC.soft, alignment: Alignment.center, child: const Text('▶️', style: TextStyle(fontSize: 26))),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(v.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppC.text, fontSize: 11.5)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _quickAccessCard(String emoji, String label, VoidCallback onTap, {bool dot = false}) {
    final card = DepthCard(
      onTap: onTap,
      margin: EdgeInsets.zero,
      pressScale: 0.93,
      pressBrighten: 0.08,
      color: AppC.tile, // black + blue mix tile (opaque, grey nahi dikhega)
      glowColor: const Color(0xFFFFE81F), // neon yellow border + glow
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1, style: TextStyle(color: AppC.text, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
    if (!dot) return card;
    // Red dot (top-right corner) = something new the student has not opened yet.
    return Stack(
      children: [
        Positioned.fill(child: card),
        Positioned(
          top: 8,
          right: 8,
          child: Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: Colors.red,
              shape: BoxShape.circle,
              border: Border.all(color: AppC.tile, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

/// Telegram / WhatsApp / YouTube / Instagram / Facebook tile that flips to the next one every
/// 3 seconds. It owns its own timer so that only THIS small widget redraws
/// (not the whole Home screen).
class _SocialRotator extends StatefulWidget {
  final AppConfigModel cfg;
  const _SocialRotator({required this.cfg});

  @override
  State<_SocialRotator> createState() => _SocialRotatorState();
}

class _SocialRotatorState extends State<_SocialRotator> {
  int _idx = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() => _idx = (_idx + 1) % 5); // 5 fixed socials
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.cfg;
    final socials = <Map<String, dynamic>>[
      {'title': 'Official Telegram', 'sub': 'Instant updates & PDFs', 'cta': 'Join', 'color': AppC.telegram, 'icon': FontAwesomeIcons.telegram, 'url': cfg.telegramUrl},
      {'title': 'Official WhatsApp', 'sub': 'Fastest notifications', 'cta': 'Follow', 'color': AppC.whatsapp, 'icon': FontAwesomeIcons.whatsapp, 'url': cfg.whatsappUrl},
      {'title': 'Official YouTube', 'sub': 'Free live classes', 'cta': 'Sub', 'color': AppC.youtube, 'icon': FontAwesomeIcons.youtube, 'url': cfg.youtubeUrl},
      {'title': 'Official Instagram', 'sub': 'Daily updates & reels', 'cta': 'Follow', 'color': AppC.instagram, 'icon': FontAwesomeIcons.instagram, 'url': kInstagramUrl},
      {'title': 'Official Facebook', 'sub': 'Join our community', 'cta': 'Like', 'color': AppC.facebook, 'icon': FontAwesomeIcons.facebookF, 'url': kFacebookUrl},
    ];
    final s = socials[_idx];
    final Color color = s['color'] as Color;
    return GestureDetector(
      onTap: () => openExternalLink(context, s['url'] as String),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(0.4))),
        child: Row(
          children: [
            CircleAvatar(backgroundColor: color, child: FaIcon(s['icon'] as FaIconData, color: Colors.white, size: 18)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s['title'] as String, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13)),
                  Text(s['sub'] as String, style: TextStyle(color: AppC.muted, fontSize: 11)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
              child: Text(s['cta'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}
