import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../services/admin_session.dart';
import '../../services/admin_stats_service.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/image_upload_service.dart';
import '../../data/notify_topics.dart';
import '../../models/models.dart';
import '../../utils/open_link.dart';
import '../../widgets/depth_card.dart';
import '../../widgets/net_image.dart';
import 'admin_login_screen.dart';
import 'admin_pdfs_tab.dart';
import 'admin_videos_tab.dart';
import 'admin_mocktests_tab.dart';
import 'admin_free_mcq_tab.dart';
import 'admin_queries_tab.dart';
import 'admin_reorder_list.dart';
import '../../app_colors.dart';

/// What the "Edit batch" dialog returns.
class _BatchEditResult {
  final String title;
  final int? price;
  final File? iconFile;
  final int validityMonths; // 0 = lifetime
  _BatchEditResult({required this.title, required this.price, required this.iconFile, required this.validityMonths});
}

/// What the "Change validity" dialog (for ONE student's access) returns.
class _ExtendResult {
  final int months; // months to add (ignored when lifetime is true)
  final bool lifetime;
  _ExtendResult({required this.months, required this.lifetime});
}

/// "Change validity" dialog for one student's access to one batch: add
/// months, or remove the time limit. Its own widget so its text controller
/// is disposed together with the dialog.
class _ExtendAccessDialog extends StatefulWidget {
  final AccessGrantModel grant;
  final String batchTitle;
  final int defaultMonths;
  const _ExtendAccessDialog({required this.grant, required this.batchTitle, required this.defaultMonths});

  @override
  State<_ExtendAccessDialog> createState() => _ExtendAccessDialogState();
}

class _ExtendAccessDialogState extends State<_ExtendAccessDialog> {
  late final TextEditingController _months = TextEditingController(text: widget.defaultMonths > 0 ? widget.defaultMonths.toString() : '1');
  String? _error;

  @override
  void dispose() {
    _months.dispose();
    super.dispose();
  }

  String _currentStatus() {
    final e = widget.grant.expiresAt;
    if (e == null) return 'Now: lifetime access (no time limit).';
    final date = DateFormat('d MMM yyyy').format(e);
    return widget.grant.isExpired ? 'Now: expired on $date.' : 'Now: valid till $date.';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppC.card,
      title: Text('Change validity', style: TextStyle(color: AppC.text)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.grant.studentEmail}\n${widget.batchTitle}', style: TextStyle(color: AppC.text70, fontSize: 12.5)),
            const SizedBox(height: 8),
            Text(_currentStatus(), style: TextStyle(color: AppC.accent, fontSize: 12.5)),
            const SizedBox(height: 10),
            TextField(
              controller: _months,
              keyboardType: TextInputType.number,
              style: TextStyle(color: AppC.text),
              decoration: InputDecoration(
                labelText: 'Add months',
                helperText: 'Counted from today, or from the current end date if it is still in the future.',
                helperMaxLines: 3,
                errorText: _error,
                labelStyle: TextStyle(color: AppC.muted),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(context, _ExtendResult(months: 0, lifetime: true)),
          child: const Text('Make lifetime'),
        ),
        ElevatedButton(
          onPressed: () {
            final n = int.tryParse(_months.text.trim());
            if (n == null || n < 1 || n > 120) {
              setState(() => _error = 'Enter a whole number of months (1 to 120).');
              return;
            }
            Navigator.pop(context, _ExtendResult(months: n, lifetime: false));
          },
          child: const Text('Extend'),
        ),
      ],
    );
  }
}

/// "Edit batch" dialog. It is its own widget so its text controllers are
/// created and disposed together with the dialog (safe, no leaks).
class _EditBatchDialog extends StatefulWidget {
  final BatchModel batch;
  const _EditBatchDialog({required this.batch});

  @override
  State<_EditBatchDialog> createState() => _EditBatchDialogState();
}

class _EditBatchDialogState extends State<_EditBatchDialog> {
  late final TextEditingController _title = TextEditingController(text: widget.batch.title);
  late final TextEditingController _price = TextEditingController(text: widget.batch.price.toString());
  late final TextEditingController _validity = TextEditingController(text: widget.batch.hasValidity ? widget.batch.validityMonths.toString() : '');
  String? _validityError;
  File? _icon;

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _validity.dispose();
    super.dispose();
  }

  Future<void> _pickIcon() async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (img != null && mounted) setState(() => _icon = File(img.path));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppC.card,
      title: Text('Edit batch', style: TextStyle(color: AppC.text)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              GestureDetector(
                onTap: _pickIcon,
                child: _icon != null
                    ? ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(_icon!, width: 48, height: 48, fit: BoxFit.cover))
                    : NetImage(url: widget.batch.iconUrl, width: 48, height: 48, fallbackIcon: '🖼️', radius: 10),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickIcon,
                  icon: const Icon(Icons.upload, size: 16),
                  label: const Text('Change icon'),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            TextField(controller: _title, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Title', labelStyle: TextStyle(color: AppC.muted))),
            TextField(controller: _price, keyboardType: TextInputType.number, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Price', labelStyle: TextStyle(color: AppC.muted))),
            TextField(
              controller: _validity,
              keyboardType: TextInputType.number,
              style: TextStyle(color: AppC.text),
              decoration: InputDecoration(
                labelText: 'Validity in months (empty = lifetime)',
                helperText: 'Applies only to students who get access AFTER you save. Students who already have access keep their own end date.',
                helperMaxLines: 4,
                errorText: _validityError,
                labelStyle: TextStyle(color: AppC.muted),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () {
            final vt = _validity.text.trim();
            final months = vt.isEmpty ? 0 : int.tryParse(vt);
            if (months == null || months < 0 || months > 120) {
              setState(() => _validityError = 'Enter a whole number of months (1 to 120), or leave empty for lifetime.');
              return;
            }
            Navigator.pop(
              context,
              _BatchEditResult(title: _title.text.trim(), price: int.tryParse(_price.text.trim()), iconFile: _icon, validityMonths: months),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});
  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final _auth = AuthService();
  final _fs = FirestoreService();
  final _imageUpload = ImageUploadService();

  // Streams are created once (not on every rebuild).
  late final Stream<List<BatchModel>> _batchesStream = _fs.streamBatches();
  late final Stream<List<AccessRequestModel>> _requestsStream = _fs.streamPendingRequests();
  // FEWER READS: loaded once (not a live listener); reloaded after every change or with the refresh button.
  late Future<List<AccessGrantModel>> _grantsFuture = _fs.fetchGrants();
  void _reloadGrants() {
    if (!mounted) return;
    setState(() => _grantsFuture = _fs.fetchGrants());
  }
  // Attempts are loaded only when the admin opens the Attempts tab (and again
  // on refresh), to save Firestore reads. Null = not loaded yet.
  Future<List<MockTestAttemptModel>>? _attemptsFuture;
  late final Stream<AppConfigModel> _configStream = _fs.streamAppConfig();
  late final Stream<List<BannerModel>> _bannersStream = _fs.streamBanners();
  late Future<int> _installFuture;
  late Future<List<int>> _activeFuture; // [active today, last 7 days, last 30 days]
  late Future<List<int>> _studentsFuture; // [total, web, today, 7 days, 30 days] signups
  late Future<StatsBundle> _bundleFuture; // today + yesterday + 7-day trend (App / Web / Unique)
  late Future<List<int>> _windowsFuture; // [unique, app, web] for last 7 days, then last 30 days
  DateTime? _anyDate; // "Check any date" card
  Future<DayStats>? _anyDateFuture;

  File? _batchIconFile;
  File? _appLogoFile;
  File? _bannerImageFile;
  String? _batchIconStatus;
  String? _brandingStatus;
  String? _bannerStatus;
  bool _busy = false; // an upload / save is in progress

  // Controllers live here (not inside build methods) and are disposed below.
  final _grantEmailCtrl = TextEditingController();
  final _grantPhoneCtrl = TextEditingController();
  final _batchTitleCtrl = TextEditingController();
  final _batchPriceCtrl = TextEditingController();
  final _batchValidityCtrl = TextEditingController(); // Add-batch form: months, empty = lifetime
  bool _batchMockOnly = false; // Add-batch form: Mock Test Series (no videos / PDFs)
  final _grantMonthsCtrl = TextEditingController(); // Manual grant: months override, empty = batch default
  final _notifyTitleCtrl = TextEditingController();
  final _notifyBodyCtrl = TextEditingController();
  String _notifyTopic = ''; // khali = sabhi students, warna exam topic (exam_bank_po ...)
  final _brandAppNameCtrl = TextEditingController();
  final _brandTaglineCtrl = TextEditingController();
  final _brandUpiCtrl = TextEditingController();
  final _brandTelegramCtrl = TextEditingController();
  final _brandPaymentTelegramCtrl = TextEditingController();
  final _brandPaymentEmailCtrl = TextEditingController();
  final _brandWhatsappCtrl = TextEditingController();
  final _brandYoutubeCtrl = TextEditingController();
  final _bannerLinkCtrl = TextEditingController();
  String? _selectedGrantBatch;
  String? _selectedBannerBatch; // Banners tab: banner opens this batch's Pay & Get page
  bool _brandFieldsLoaded = false; // only prefill the text fields once, so admin's in-progress edits aren't overwritten by every live snapshot

  @override
  void initState() {
    super.initState();
    _setAdminAlerts(true);
    Future.microtask(() => adminSignedIn.value = true);
    _tabs = TabController(length: 12, vsync: this);
    _loadStats();
  }

  // Everything on the Stats tab. Small counts are cached on the phone for 10 minutes and past
  // days are saved for good, so opening / re-opening the panel costs very few reads.
  // [force] = fetch today's numbers again; [forceAll] = also re-count the past days.
  void _loadStats({bool force = false, bool forceAll = false}) {
    _installFuture = AdminStatsService.cachedInts('installs', () async => [await _fs.installCount()], force: force)
        .then((l) => l.first);
    _activeFuture = AdminStatsService.cachedInts('active', _loadActiveCounts, force: force);
    _studentsFuture = AdminStatsService.cachedInts('students', _loadStudentCounts, force: force);
    _bundleFuture = AdminStatsService.loadBundle(force: force, forceAll: forceAll);
    _windowsFuture = AdminStatsService.cachedInts('windows', AdminStatsService.windows,
        ttl: const Duration(minutes: 30), force: force || forceAll);
  }

  // Registered students: [total, web signups, signed up today, last 7 days, last 30 days].
  // App signups = total - web (older accounts have no `source` field).
  Future<List<int>> _loadStudentCounts() {
    final n = DateTime.now();
    return Future.wait([
      _fs.studentCount(),
      _fs.studentCountFromSource('web'),
      _fs.studentsSignedUpSince(DateTime(n.year, n.month, n.day)),
      _fs.studentsSignedUpSince(DateTime(n.year, n.month, n.day - 6)),
      _fs.studentsSignedUpSince(DateTime(n.year, n.month, n.day - 29)),
    ]);
  }

  // Phones that opened the app today / in the last 7 days / in the last 30 days
  // (calendar days, counting today).
  Future<List<int>> _loadActiveCounts() {
    final n = DateTime.now();
    return Future.wait([
      _fs.activeCountSince(DateTime(n.year, n.month, n.day)),
      _fs.activeCountSince(DateTime(n.year, n.month, n.day - 6)),
      _fs.activeCountSince(DateTime(n.year, n.month, n.day - 29)),
    ]);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _grantEmailCtrl.dispose();
    _grantPhoneCtrl.dispose();
    _batchTitleCtrl.dispose();
    _batchPriceCtrl.dispose();
    _batchValidityCtrl.dispose();
    _grantMonthsCtrl.dispose();
    _notifyTitleCtrl.dispose();
    _notifyBodyCtrl.dispose();
    _brandAppNameCtrl.dispose();
    _brandTaglineCtrl.dispose();
    _brandUpiCtrl.dispose();
    _brandTelegramCtrl.dispose();
    _brandPaymentTelegramCtrl.dispose();
    _brandPaymentEmailCtrl.dispose();
    _brandWhatsappCtrl.dispose();
    _brandYoutubeCtrl.dispose();
    _bannerLinkCtrl.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm(String title, String message, {String action = 'Delete'}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppC.card,
        title: Text(title, style: TextStyle(color: AppC.text)),
        content: Text(message, style: TextStyle(color: AppC.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  // Admin ke phone par "nayi query aayi" push ke liye. Sirf admin panel khulne
  // par subscribe hota hai, logout par hat jaata hai; students ko ye nahi milta.
  Future<void> _setAdminAlerts(bool on) async {
    try {
      final messaging = FirebaseMessaging.instance;
      if (on) {
        await messaging.subscribeToTopic('admin_alerts');
      } else {
        await messaging.unsubscribeFromTopic('admin_alerts');
      }
    } catch (_) {
      // Offline etc. - agli baar panel kholne par dobara try hoga.
    }
  }

  Future<void> _logout() async {
    await _setAdminAlerts(false);
    await _auth.logout();
    adminSignedIn.value = false;
    if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AdminLoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        actions: [IconButton(icon: Icon(Icons.logout, color: Colors.red), onPressed: _logout)],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          indicatorColor: const Color(0xFFFFFF29),
          labelColor: const Color(0xFFFFFF29),
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(text: 'Stats'),
            Tab(text: 'Grants'),
            Tab(text: 'Batches'),
            Tab(text: 'PDFs'),
            Tab(text: 'Videos'),
            Tab(text: 'Mock Tests'),
            Tab(text: 'Free MCQs'),
            Tab(text: 'Attempts'),
            Tab(text: 'Branding'),
            Tab(text: 'Banners'),
            Tab(text: 'Notify'),
            Tab(text: 'Queries'),
          ],
        ),
      ),
      // Swiping is switched off so a sideways finger-slip while typing can
      // never jump to another tab. Tap a tab title to change tabs.
      body: TabBarView(
        controller: _tabs,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _statsTab(),
          _grantsTab(),
          _batchesTab(),
          const AdminPdfsTab(),
          const AdminVideosTab(),
          const AdminMockTestsTab(),
          const AdminFreeMcqTab(),
          Builder(builder: (_) => _attemptsTab()), // Builder = built lazily, only when tab is opened
          _brandingTab(),
          _bannersTab(),
          _notifyTab(),
          const AdminQueriesTab(),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Manual grant: no code. Just tells the admin it is done and lets them
  // inform the student (WhatsApp / email) if they want to.
  // ------------------------------------------------------------------
  Future<void> _showNoCodeGrantDialog(String email, {String phone = '', DateTime? expiresAt}) {
    final hasPhone = phone.trim().isNotEmpty;
    final validityNote = expiresAt != null ? ' Your access is valid till ${DateFormat('d MMM yyyy').format(expiresAt)}.' : '';
    final message = 'Yash Study Hub: your batch access is ready. No code needed \u2014 just log in to the app with your email ($email) and open your batch.$validityNote';
    return showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppC.card,
        title: Text('Access granted', style: TextStyle(color: AppC.text)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(email, style: TextStyle(color: AppC.text, fontWeight: FontWeight.w600, fontSize: 14)),
            const SizedBox(height: 8),
            Text(
              'No access code is needed. The batch opens for this student as soon as they log in with this email.',
              style: TextStyle(color: AppC.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            Text(
              expiresAt != null ? 'Valid till ${DateFormat('d MMM yyyy').format(expiresAt)}' : 'Lifetime access (no time limit)',
              style: TextStyle(color: AppC.text70, fontSize: 12.5),
            ),
            if (hasPhone) ...[
              const SizedBox(height: 8),
              Text('Number: $phone', style: TextStyle(color: AppC.muted, fontSize: 12)),
            ],
          ],
        ),
        actions: [
          if (hasPhone)
            TextButton(
              onPressed: () async {
                var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
                if (digits.length == 10) digits = '91$digits'; // Indian number typed without country code
                await openExternalLink(dialogContext, 'https://wa.me/$digits?text=${Uri.encodeComponent(message)}');
              },
              child: const Text('Tell on WhatsApp'),
            ),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Done')),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Access code dialog (after granting access)
  // ------------------------------------------------------------------
  Future<void> _showAccessCodeDialog(String email, String code, {String phone = '', DateTime? expiresAt}) {
    final hasPhone = phone.trim().isNotEmpty;
    final validityNote = expiresAt != null ? ' Your access is valid till ${DateFormat('d MMM yyyy').format(expiresAt)}.' : '';
    final message = 'Yash Study Hub: your access code is $code. Open the app, go to your batch and tap "Check Access", then enter this code with your email ($email).$validityNote';
    return showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppC.card,
        title: Text('Access granted', style: TextStyle(color: AppC.text)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hasPhone
                  ? 'The student gave a WhatsApp/phone number \u2014 send the code with the button below (they need the email AND this code to unlock):'
                  : 'The student did not give a phone/WhatsApp number \u2014 you can send the code by email (from your own email app), or any other way you can reach this student:',
              style: TextStyle(color: AppC.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(color: AppC.bg, borderRadius: BorderRadius.circular(10)),
                child: Text(code, style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 22, letterSpacing: 4)),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                expiresAt != null ? 'Valid till ${DateFormat('d MMM yyyy').format(expiresAt)}' : 'Lifetime access (no time limit)',
                style: TextStyle(color: AppC.text70, fontSize: 12.5),
              ),
            ),
            if (hasPhone) ...[
              const SizedBox(height: 12),
              Text('Number: $phone', style: TextStyle(color: AppC.muted, fontSize: 12)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Code copied')));
            },
            child: const Text('Copy code'),
          ),
          if (hasPhone)
            TextButton(
              onPressed: () async {
                // wa.me needs digits only (no +, spaces, dashes) and a country code.
                var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
                if (digits.length == 10) digits = '91$digits'; // Indian number typed without country code
                await openExternalLink(dialogContext, 'https://wa.me/$digits?text=${Uri.encodeComponent(message)}');
              },
              child: const Text('Open WhatsApp'),
            )
          else
            TextButton(
              onPressed: () async {
                final url = 'mailto:$email?subject=${Uri.encodeComponent('Yash Study Hub access code')}&body=${Uri.encodeComponent(message)}';
                final ok = await openExternalLink(dialogContext, url);
                if (!ok && dialogContext.mounted) {
                  // No email app could be opened — copy everything needed so
                  // the admin can still send it manually.
                  await Clipboard.setData(ClipboardData(text: '$email \u2014 $message'));
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(content: Text('No email app found \u2014 email + code copied instead, paste it wherever you\u2019ll send it.')),
                    );
                  }
                }
              },
              child: const Text('Email code'),
            ),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Done')),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Stats
  // ------------------------------------------------------------------
  Widget _statNum(String value, String label) => Expanded(
        child: Column(children: [
          Text(value, style: TextStyle(color: AppC.text, fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, style: TextStyle(color: AppC.muted, fontSize: 12)),
        ]),
      );

  Widget _statTitle(IconData icon, String text) => Row(children: [
        Icon(icon, color: AppC.accent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13)),
        ),
      ]);

  Widget _statNote(String text) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(text, style: TextStyle(color: AppC.muted, fontSize: 11)),
      );

  Widget _statError(Object? e) => e == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Could not load the count: $e', style: TextStyle(color: AppC.orange, fontSize: 11)),
        );

  Widget _statCard(Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DepthCard(child: Padding(padding: const EdgeInsets.all(16), child: child)),
      );

  void _refreshStats({bool all = false}) => setState(() {
        _loadStats(force: true, forceAll: all);
        final d = _anyDate;
        if (d != null) _anyDateFuture = AdminStatsService.forDate(d);
      });

  Future<void> _pickStatsDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _anyDate ?? DateTime(now.year, now.month, now.day - 1),
      firstDate: DateTime(now.year, now.month, now.day - 44),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _anyDate = picked;
      _anyDateFuture = AdminStatsService.forDate(picked);
    });
  }

  Widget _statsTab() {
    return RefreshIndicator(
      onRefresh: () async {
        _refreshStats();
        try {
          await _bundleFuture;
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _statsTopBar(),
          const SizedBox(height: 4),
          _registeredCard(),
          _activePhonesCard(),
          _openedCard(),
          _trendCard(),
          _windowsCard(),
          _anyDateCard(),
          _installsCard(),
        ],
      ),
    );
  }

  Widget _statsTopBar() => FutureBuilder<StatsBundle>(
        future: _bundleFuture,
        builder: (context, snap) {
          final done = snap.connectionState == ConnectionState.done && snap.data != null;
          final label = !done
              ? 'Loading... / लोड हो रहा है'
              : 'Updated ${DateFormat('h:mm a').format(snap.data!.fetchedAt)} \u2022 about ${AdminStatsService.reads} reads this session';
          return Row(children: [
            Expanded(child: Text(label, style: TextStyle(color: AppC.muted, fontSize: 11))),
            IconButton(
              tooltip: 'Refresh today',
              icon: Icon(Icons.refresh, color: AppC.muted),
              onPressed: () => _refreshStats(),
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: AppC.muted),
              onSelected: (_) => _refreshStats(all: true),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'all', child: Text('Re-count all days (more reads)')),
              ],
            ),
          ]);
        },
      );

  // Phones that opened the app (anonymous install ids) - today / 7 / 30 days.
  Widget _activePhonesCard() => _statCard(FutureBuilder<List<int>>(
        future: _activeFuture,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          String v(int i) => loading ? '...' : ((snap.hasError || snap.data == null) ? '?' : '${snap.data![i]}');
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _statTitle(Icons.bolt, 'Active students (phones that opened the app)'),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _statNum(v(0), 'Today'),
              _statNum(v(1), 'Last 7 days'),
              _statNum(v(2), 'Last 30 days'),
            ]),
            _statError(snap.error),
            _statNote(
                'Only phones that have opened the updated app are counted. Reinstall = counted again. / केवल अपडेटेड ऐप खोलने वाले फ़ोन गिने जाते हैं।'),
          ]);
        },
      ));

  // Unique students + App + Web, for today and yesterday.
  Widget _openedCard() => _statCard(FutureBuilder<StatsBundle>(
        future: _bundleFuture,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          final b = (!loading && !snap.hasError) ? snap.data : null;
          final t = b?.today;
          final y = b?.yesterday;
          String v(DayStats? d, int Function(DayStats) f) => loading ? '...' : (d == null ? '?' : '${f(d)}');
          Widget block(String title, List<String> labels, List<int Function(DayStats)> getters) =>
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var k = 0; k < labels.length; k++) _statNum(v(t, getters[k]), labels[k]),
                ]),
                const SizedBox(height: 6),
                Text(
                  'Yesterday / कल: ${[for (var k = 0; k < labels.length; k++) '${labels[k]} ${v(y, getters[k])}'].join('  \u2022  ')}',
                  style: TextStyle(color: AppC.muted, fontSize: 11),
                ),
              ]);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _statTitle(Icons.devices, 'Students who opened today / आज कितने students ने खोला'),
            const SizedBox(height: 14),
            block('\u{1F464} Unique students (App + Web) / कुल अलग-अलग students', const [
              'Unique',
              'Both App & Web',
              'Only App',
              'Only Web',
            ], <int Function(DayStats)>[
              (d) => d.unique,
              (d) => d.both,
              (d) => d.app - d.both,
              (d) => d.web - d.both,
            ]),
            // Share of all registered students that opened today (no extra reads: cached counts).
            FutureBuilder<List<int>>(
              future: _studentsFuture,
              builder: (context, ss) {
                final total = (ss.data != null && ss.data!.isNotEmpty) ? ss.data![0] : 0;
                if (t == null || total <= 0) return const SizedBox.shrink();
                final pct = (t.unique * 100 / total).toStringAsFixed(1);
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Today: $pct% of ${total} registered students / आज ${pct}% students',
                      style: TextStyle(color: AppC.muted, fontSize: 11)),
                );
              },
            ),
            const SizedBox(height: 16),
            block('\u{1F4F1} App', const ['Total', 'Phone', 'Tablet'], <int Function(DayStats)>[
              (d) => d.app,
              (d) => d.appPhone,
              (d) => d.appTablet,
            ]),
            const SizedBox(height: 16),
            block('\u{1F310} Web', const ['Total', 'Phone', 'Tablet', 'Desktop / Laptop'], <int Function(DayStats)>[
              (d) => d.web,
              (d) => d.webPhone,
              (d) => d.webTablet,
              (d) => d.webComputer,
            ]),
            _statError(snap.error),
            _statNote(
              'Each student is counted once per day for each device type (someone who used phone and computer shows in both). '
              'Unique = App + Web minus the students who used both. '
              'A browser cannot tell a laptop from a desktop, so they are shown together. Day = this phone\u2019s date.',
            ),
          ]);
        },
      ));

  // Last 7 days: bars (unique students) + a small table.
  Widget _trendCard() => _statCard(FutureBuilder<StatsBundle>(
        future: _bundleFuture,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          final rows = (!loading && !snap.hasError && snap.data != null) ? snap.data!.trend : <DayRow>[];
          Widget body;
          if (rows.isEmpty) {
            body = Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(loading ? '...' : '?', style: TextStyle(color: AppC.text, fontSize: 24, fontWeight: FontWeight.bold)),
            );
          } else {
            var maxV = 1;
            for (final r in rows) {
              final u = r.stats?.unique ?? 0;
              if (u > maxV) maxV = u;
            }
            final done = rows.sublist(0, rows.length - 1); // today is not finished yet
            var sum = 0;
            DayRow? best;
            for (final r in done) {
              final u = r.stats?.unique ?? 0;
              sum += u;
              if (best == null || u > (best.stats?.unique ?? 0)) best = r;
            }
            final avg = done.isEmpty ? 0 : (sum / done.length).round();
            Widget cell(String t, {int flex = 1, bool bold = false, TextAlign a = TextAlign.center}) => Expanded(
                  flex: flex,
                  child: Text(t,
                      textAlign: a,
                      style: TextStyle(color: bold ? AppC.text : AppC.muted, fontSize: 12, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
                );
            body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                height: 132,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i < rows.length; i++)
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text('${rows[i].stats?.unique ?? 0}', style: TextStyle(color: AppC.text, fontSize: 12, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Container(
                          height: 6 + 78 * (rows[i].stats?.unique ?? 0) / maxV,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: i == rows.length - 1 ? AppC.orange : AppC.accent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(DateFormat('E').format(rows[i].date), style: TextStyle(color: AppC.muted, fontSize: 11)),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                cell('Date', flex: 3, a: TextAlign.left, bold: true),
                cell('App', bold: true),
                cell('Web', bold: true),
                cell('Unique', bold: true),
              ]),
              const Divider(height: 10),
              for (final r in rows.reversed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    cell(DateFormat('EEE, d MMM').format(r.date) + (r == rows.last ? ' (today)' : ''), flex: 3, a: TextAlign.left),
                    cell('${r.stats?.app ?? '?'}'),
                    cell('${r.stats?.web ?? '?'}'),
                    cell('${r.stats?.unique ?? '?'}', bold: true),
                  ]),
                ),
              const SizedBox(height: 6),
              Text(
                'Average / day (finished days): $avg${best == null ? '' : '  \u2022  Best day: ${DateFormat('EEE d MMM').format(best.date)} (${best.stats?.unique ?? 0})'}',
                style: TextStyle(color: AppC.text70, fontSize: 12),
              ),
            ]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _statTitle(Icons.bar_chart, 'Last 7 days / पिछले 7 दिन (Unique students)'),
            const SizedBox(height: 14),
            body,
            _statError(snap.error),
            _statNote(
              'Finished days are counted once and saved on this phone (no repeat reads). App days are exact from the day this update is installed. '
              'Web saves only each student\u2019s last day, so Web numbers of past days can be lower than real. / पुराने दिन एक बार गिनकर फ़ोन में सेव हो जाते हैं।',
            ),
          ]);
        },
      ));

  // Unique students over the last 7 / 30 days (from "last opened" fields).
  Widget _windowsCard() => _statCard(FutureBuilder<List<int>>(
        future: _windowsFuture,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          String v(int i) => loading ? '...' : ((snap.hasError || snap.data == null || snap.data!.length <= i) ? '?' : '${snap.data![i]}');
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _statTitle(Icons.groups, 'Unique students: 7 / 30 days / अलग-अलग students'),
            const SizedBox(height: 14),
            Text('Last 7 days / पिछले 7 दिन', style: TextStyle(color: AppC.muted, fontSize: 12)),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _statNum(v(0), 'Unique'),
              _statNum(v(1), 'App'),
              _statNum(v(2), 'Web'),
            ]),
            const SizedBox(height: 14),
            Text('Last 30 days / पिछले 30 दिन', style: TextStyle(color: AppC.muted, fontSize: 12)),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _statNum(v(3), 'Unique'),
              _statNum(v(4), 'App'),
              _statNum(v(5), 'Web'),
            ]),
            _statError(snap.error),
            _statNote('Saved for 30 minutes, so opening this tab again costs no reads. Unique is never lower than App or Web.'),
          ]);
        },
      ));

  // Pick any date of the last 45 days.
  Widget _anyDateCard() => _statCard(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _statTitle(Icons.event, 'Check any date / कोई भी तारीख देखें'),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _pickStatsDate,
          icon: const Icon(Icons.calendar_month),
          label: Text(_anyDate == null ? 'Pick a date / तारीख चुनें' : DateFormat('EEE, d MMM yyyy').format(_anyDate!)),
        ),
        if (_anyDateFuture != null)
          FutureBuilder<DayStats>(
            future: _anyDateFuture,
            builder: (context, snap) {
              final loading = snap.connectionState != ConnectionState.done;
              final d = (!loading && !snap.hasError) ? snap.data : null;
              String v(int Function(DayStats) f) => loading ? '...' : (d == null ? '?' : '${f(d)}');
              return Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _statNum(v((x) => x.unique), 'Unique'),
                    _statNum(v((x) => x.app), 'App'),
                    _statNum(v((x) => x.web), 'Web'),
                    _statNum(v((x) => x.both), 'Both'),
                  ]),
                  _statError(snap.error),
                ]),
              );
            },
          ),
        _statNote('Works for the last 45 days. Each new date costs about 6 reads, then it is saved on this phone.'),
      ]));

  Widget _registeredCard() => _statCard(FutureBuilder<List<int>>(
        future: _studentsFuture,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          final ok = !loading && !snap.hasError && snap.data != null;
          String v(int i) => loading ? '...' : (ok ? '${snap.data![i]}' : '?');
          // App signups = total - web (older accounts have no source tag).
          final appCount = ok ? '${(snap.data![0] - snap.data![1]).clamp(0, 1 << 31)}' : (loading ? '...' : '?');
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _statTitle(Icons.how_to_reg, 'Registered students (App + Web)'),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _statNum(v(0), 'Total'),
              _statNum(appCount, 'From App'),
              _statNum(v(1), 'From Web'),
            ]),
            const SizedBox(height: 14),
            Text('New signups', style: TextStyle(color: AppC.muted, fontSize: 12)),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _statNum(v(2), 'Today'),
              _statNum(v(3), 'Last 7 days'),
              _statNum(v(4), 'Last 30 days'),
            ]),
            _statError(snap.error),
            _statNote(
                'Counts only, no personal info. Accounts made before this update have no date, so they are in Total but not in "New signups". / पुराने अकाउंट Total में गिने जाते हैं, "New signups" में नहीं।'),
          ]);
        },
      ));

  Widget _installsCard() => _statCard(FutureBuilder<int>(
        future: _installFuture,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          final countText = loading ? '...' : (snap.hasError ? '?' : '${snap.data ?? 0}');
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.people, color: AppC.accent),
            const SizedBox(height: 6),
            Text(countText, style: TextStyle(color: AppC.text, fontSize: 24, fontWeight: FontWeight.bold)),
            Text('App installs (only counting)', style: TextStyle(color: AppC.muted, fontSize: 12)),
            _statError(snap.error),
          ]);
        },
      ));

  // ------------------------------------------------------------------
  // Grants
  // ------------------------------------------------------------------
  // [months] = how long the access lasts (0 = lifetime).
  //
  // [requireCode] = true: normal grant from the pending-request queue (a code
  // is made and given to the student). false: Manual grant — no code at all.
  Future<void> _grant(String email, String batchId, {String phone = '', int months = 0, bool requireCode = true}) async {
    try {
      final res = await _fs.grantAccess(email, batchId, months: months, requireCode: requireCode);
      _reloadGrants();
      if (!mounted) return;
      if (requireCode) {
        await _showAccessCodeDialog(email, res.code, phone: phone, expiresAt: res.expiresAt);
      } else {
        await _showNoCodeGrantDialog(email, phone: phone, expiresAt: res.expiresAt);
      }
    } catch (e) {
      _snack('Could not grant access: $e');
    }
  }

  String _batchTitleFor(List<BatchModel> batches, String id) {
    for (final b in batches) {
      if (b.id == id) return b.title;
    }
    return '(deleted batch)';
  }

  // The batch's own validity (months); 0 = lifetime / batch not found.
  int _batchValidityFor(List<BatchModel> batches, String? id) {
    for (final b in batches) {
      if (b.id == id) return b.validityMonths;
    }
    return 0;
  }

  Future<void> _changeValidity(AccessGrantModel g, String batchTitle, int defaultMonths) async {
    final r = await showDialog<_ExtendResult>(
      context: context,
      builder: (_) => _ExtendAccessDialog(grant: g, batchTitle: batchTitle, defaultMonths: defaultMonths),
    );
    if (r == null) return;
    try {
      if (r.lifetime) {
        await _fs.makeAccessLifetime(g.studentEmail, g.batchId);
        _reloadGrants();
        _snack('Now lifetime access');
      } else {
        final until = await _fs.extendAccess(g.studentEmail, g.batchId, r.months);
        _reloadGrants();
        _snack('Valid till ${DateFormat('d MMM yyyy').format(until)}');
      }
    } catch (e) {
      _snack('Could not change validity: $e');
    }
  }

  Widget _grantsTab() {
    return StreamBuilder<List<BatchModel>>(
      stream: _batchesStream,
      builder: (context, snap) {
        final batches = snap.data ?? <BatchModel>[];
        _selectedGrantBatch ??= batches.isNotEmpty ? batches.first.id : null;
        if (_selectedGrantBatch != null && !batches.any((b) => b.id == _selectedGrantBatch)) {
          _selectedGrantBatch = batches.isNotEmpty ? batches.first.id : null;
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Pending requests', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15)),
            Text('The student entered their email in the app but doesn\u2019t have access yet \u2014 grant it here in one tap.', style: TextStyle(color: AppC.muted, fontSize: 11)),
            const SizedBox(height: 10),
            StreamBuilder<List<AccessRequestModel>>(
              stream: _requestsStream,
              builder: (context, reqSnap) {
                if (reqSnap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text('Could not load requests: ${reqSnap.error}', style: TextStyle(color: AppC.orange, fontSize: 12)),
                  );
                }
                final requests = reqSnap.data ?? <AccessRequestModel>[];
                if (requests.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text('No pending requests', style: TextStyle(color: AppC.muted, fontSize: 12)),
                  );
                }
                return Column(
                  children: requests.map((r) {
                    final ph = r.studentPhone.trim();
                    final isUtr = RegExp(r'^UTR-\d{4}$', caseSensitive: false).hasMatch(ph);
                    final isOrd = RegExp(r'^YSH-\d{4,}$', caseSensitive: false).hasMatch(ph);
                    final isAuto = isUtr || isOrd;
                    final refLabel = isUtr
                        ? '\u{1F9FE} UTR: ...${ph.substring(4)}'
                        : (isOrd ? '\u{1F9FE} $ph' : (ph.isNotEmpty ? '\u{1F4F1} $ph' : '(no UTR/phone)'));
                    return DepthCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(
                          r.studentName.isNotEmpty ? '${r.studentName} (${r.studentEmail})' : r.studentEmail,
                          style: TextStyle(color: AppC.text, fontSize: 13),
                        ),
                        subtitle: Text(
                          '${r.batchTitle} \u2022 $refLabel',
                          style: TextStyle(color: isAuto ? AppC.accent : AppC.muted, fontSize: 12, fontWeight: isAuto ? FontWeight.w600 : FontWeight.normal),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Grant access',
                              icon: Icon(Icons.check_circle, color: AppC.greenDeep),
                              onPressed: () => _grant(
                                r.studentEmail,
                                r.batchId,
                                phone: isAuto ? '' : r.studentPhone,
                                months: _batchValidityFor(batches, r.batchId),
                                requireCode: !isAuto,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Dismiss (payment not received)',
                              icon: Icon(Icons.close, color: AppC.red),
                              onPressed: () async {
                                final ok = await _confirm(
                                  'Dismiss payment request?',
                                  'Dismiss this payment request? / क्या इस पेमेंट रिक्वेस्ट को हटा दें?',
                                  action: 'Dismiss',
                                );
                                if (!ok) return;
                                try {
                                  await _fs.dismissAccessRequest(r.id);
                                  _snack('Request dismissed');
                                } catch (e) {
                                  _snack('Could not dismiss: $e');
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            Divider(color: AppC.divider, height: 30),
            Text('Manual grant', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15)),
            Text('No access code is needed here \u2014 the student just logs in with this email and the batch opens by itself. (A code is only used when the student sends an Access Request.)', style: TextStyle(color: AppC.muted, fontSize: 11)),
            const SizedBox(height: 8),
            TextField(controller: _grantEmailCtrl, keyboardType: TextInputType.emailAddress, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Student email', labelStyle: TextStyle(color: AppC.muted))),
            const SizedBox(height: 10),
            TextField(controller: _grantPhoneCtrl, keyboardType: TextInputType.phone, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'WhatsApp/phone (optional, if you have it)', labelStyle: TextStyle(color: AppC.muted))),
            const SizedBox(height: 10),
            DropdownButton<String>(
              value: _selectedGrantBatch,
              dropdownColor: AppC.card,
              isExpanded: true,
              hint: Text('Choose a batch', style: TextStyle(color: AppC.muted)),
              items: batches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.title, style: TextStyle(color: AppC.text)))).toList(),
              onChanged: (v) => setState(() => _selectedGrantBatch = v),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: _grantMonthsCtrl,
              keyboardType: TextInputType.number,
              style: TextStyle(color: AppC.text),
              decoration: InputDecoration(
                labelText: 'Validity in months (empty = batch default: ${_batchValidityFor(batches, _selectedGrantBatch) > 0 ? monthsText(_batchValidityFor(batches, _selectedGrantBatch)) : 'lifetime'})',
                helperText: 'Type 0 for lifetime access.',
                labelStyle: TextStyle(color: AppC.muted),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: () async {
                final email = _grantEmailCtrl.text.trim();
                final batchId = _selectedGrantBatch;
                if (email.isEmpty || batchId == null) {
                  _snack('Enter the student email and choose a batch.');
                  return;
                }
                final mt = _grantMonthsCtrl.text.trim();
                int months = _batchValidityFor(batches, batchId);
                if (mt.isNotEmpty) {
                  final n = int.tryParse(mt);
                  if (n == null || n < 0 || n > 120) {
                    _snack('Validity must be a whole number of months (0 = lifetime, or leave empty for the batch default).');
                    return;
                  }
                  months = n;
                }
                final phone = _grantPhoneCtrl.text.trim();
                _grantEmailCtrl.clear();
                _grantPhoneCtrl.clear();
                _grantMonthsCtrl.clear();
                await _grant(email, batchId, phone: phone, months: months, requireCode: false);
              },
              child: const Text('Grant access (no code needed)'),
            ),
            Divider(color: AppC.divider, height: 34),
            Row(
              children: [
                Expanded(child: Text('Students who have access', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15))),
                IconButton(tooltip: 'Refresh list', icon: Icon(Icons.refresh, color: AppC.accent, size: 20), onPressed: _reloadGrants),
              ],
            ),
            Text('Tap the red button to take access back (the student is locked out the next time they open the batch).', style: TextStyle(color: AppC.muted, fontSize: 11)),
            const SizedBox(height: 10),
            FutureBuilder<List<AccessGrantModel>>(
              future: _grantsFuture,
              builder: (context, gSnap) {
                if (gSnap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text('Could not load the list: ${gSnap.error}', style: TextStyle(color: AppC.orange, fontSize: 12)),
                  );
                }
                if (!gSnap.hasData) return const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Center(child: CircularProgressIndicator()));
                final grants = gSnap.data!;
                if (grants.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text('Nobody has access yet.', style: TextStyle(color: AppC.muted, fontSize: 12)),
                  );
                }
                return Column(
                  children: grants
                      .map((g) => DepthCard(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              title: Text(g.studentEmail, style: TextStyle(color: AppC.text, fontSize: 13)),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_batchTitleFor(batches, g.batchId), style: TextStyle(color: AppC.muted, fontSize: 12)),
                                  Text(
                                    g.expiresAt == null
                                        ? 'Lifetime'
                                        : (g.isExpired ? 'Expired on ${DateFormat('d MMM yyyy').format(g.expiresAt!)}' : 'Valid till ${DateFormat('d MMM yyyy').format(g.expiresAt!)}'),
                                    style: TextStyle(color: g.isExpired ? AppC.red : AppC.green, fontSize: 11.5, fontWeight: FontWeight.w600),
                                  ),
                                  if (!g.codeRequired) Text('Manual grant \u2022 no code needed', style: TextStyle(color: AppC.sky, fontSize: 11)),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Change validity / renew',
                                    icon: Icon(Icons.event_repeat, color: AppC.accent, size: 20),
                                    onPressed: () => _changeValidity(g, _batchTitleFor(batches, g.batchId), _batchValidityFor(batches, g.batchId)),
                                  ),
                                  IconButton(
                                    tooltip: 'Take access back',
                                    icon: Icon(Icons.block, color: AppC.red, size: 20),
                                    onPressed: () async {
                                      final ok = await _confirm('Take access back?', '${g.studentEmail} will no longer be able to open "${_batchTitleFor(batches, g.batchId)}".', action: 'Take back');
                                      if (!ok) return;
                                      try {
                                        await _fs.revokeAccess(g.studentEmail, g.batchId);
                                        _reloadGrants();
                                        _snack('Access taken back');
                                      } catch (e) {
                                        _snack('Could not take access back: $e');
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ))
                      .toList(),
                );
              },
            ),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------------
  // Batches
  // ------------------------------------------------------------------
  Future<void> _addBatch() async {
    if (_busy) return;
    final p = int.tryParse(_batchPriceCtrl.text.trim()) ?? 0;
    if (_batchTitleCtrl.text.trim().isEmpty || p <= 0) {
      _snack('Enter a batch title and a price greater than 0.');
      return;
    }
    final vt = _batchValidityCtrl.text.trim();
    final validityMonths = vt.isEmpty ? 0 : int.tryParse(vt);
    if (validityMonths == null || validityMonths < 0 || validityMonths > 120) {
      _snack('Validity must be a whole number of months (1 to 120), or leave it empty for lifetime.');
      return;
    }
    setState(() {
      _busy = true;
      _batchIconStatus = null;
    });
    String? iconUrl;
    if (_batchIconFile != null) {
      try {
        iconUrl = await _imageUpload.uploadImage(_batchIconFile!);
      } on ImageUploadNotConfiguredException catch (e) {
        if (mounted) setState(() => _batchIconStatus = e.message);
      } catch (e) {
        // The batch still gets added (the icon is optional); the admin sees
        // exactly what happened and can add the icon later with Edit.
        if (mounted) setState(() => _batchIconStatus = 'Icon upload failed ($e) \u2014 the batch was added without an icon. You can add the icon later with the Edit button.');
      }
    }
    try {
      await _fs.addBatch(BatchModel(id: '', title: _batchTitleCtrl.text.trim(), price: p, iconUrl: iconUrl, validityMonths: validityMonths, mockOnly: _batchMockOnly));
      _batchTitleCtrl.clear();
      _batchPriceCtrl.clear();
      _batchValidityCtrl.clear();
      if (mounted) {
        setState(() {
          _batchIconFile = null;
          _batchMockOnly = false;
        });
      }
      _snack('Batch added');
    } catch (e) {
      _snack('Could not add the batch: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _editBatch(BatchModel b) async {
    final r = await showDialog<_BatchEditResult>(
      context: context,
      builder: (_) => _EditBatchDialog(batch: b),
    );
    if (r == null) return;
    String? iconUrl;
    if (r.iconFile != null) {
      try {
        iconUrl = await _imageUpload.uploadImage(r.iconFile!);
      } on ImageUploadNotConfiguredException catch (e) {
        _snack(e.message);
      } catch (e) {
        _snack('Icon upload failed: $e');
      }
    }
    try {
      await _fs.updateBatch(b.id, title: r.title.isEmpty ? null : r.title, price: r.price, iconUrl: iconUrl, validityMonths: r.validityMonths);
      _snack('Batch updated');
    } catch (e) {
      _snack('Update failed: $e');
    }
  }

  Future<void> _deleteBatchConfirm(BatchModel b) async {
    final ok = await _confirm(
      'Delete batch?',
      'Delete "${b.title}"? All its PDFs, videos, folders and the students\u2019 access records will be deleted too. (A PDF folder that is also in another batch stays in that other batch.) This cannot be undone.',
    );
    if (!ok) return;
    try {
      await _fs.deleteBatch(b.id);
      _snack('Batch deleted');
    } catch (e) {
      _snack('Delete failed: $e');
    }
  }

  Widget _batchesTab() {
    Future<void> pickIcon() async {
      final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
      if (img != null && mounted) setState(() => _batchIconFile = File(img.path));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Add new batch', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 10),
        Text('Batch icon/picture', style: TextStyle(color: AppC.muted, fontSize: 11)),
        const SizedBox(height: 6),
        Row(children: [
          GestureDetector(
            onTap: pickIcon,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: AppC.bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppC.line2)),
              child: _batchIconFile != null ? ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(_batchIconFile!, fit: BoxFit.cover)) : Icon(Icons.image, color: AppC.muted),
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(onPressed: pickIcon, icon: const Icon(Icons.upload, size: 16), label: const Text('Upload from phone')),
        ]),
        if (_batchIconStatus != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_batchIconStatus!, style: TextStyle(color: AppC.orange, fontSize: 11))),
        const SizedBox(height: 14),
        TextField(controller: _batchTitleCtrl, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Batch title', labelStyle: TextStyle(color: AppC.muted))),
        TextField(controller: _batchPriceCtrl, keyboardType: TextInputType.number, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Price (number only)', labelStyle: TextStyle(color: AppC.muted))),
        TextField(
          controller: _batchValidityCtrl,
          keyboardType: TextInputType.number,
          style: TextStyle(color: AppC.text),
          decoration: InputDecoration(
            labelText: 'Validity in months (empty = lifetime)',
            helperText: 'How long a student keeps access after you grant it, e.g. 6.',
            labelStyle: TextStyle(color: AppC.muted),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: AppC.accent,
          title: Text('Mock Test Series only', style: TextStyle(color: AppC.text, fontSize: 14)),
          subtitle: Text('No videos / PDFs - only mock tests. Add its folders from the Mock Tests tab.', style: TextStyle(color: AppC.muted, fontSize: 11)),
          value: _batchMockOnly,
          onChanged: (v) => setState(() => _batchMockOnly = v),
        ),
        const SizedBox(height: 10),
        ElevatedButton(
          onPressed: _busy ? null : _addBatch,
          child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Add batch'),
        ),
        Divider(color: AppC.divider, height: 34),
        Text('Existing batches', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        StreamBuilder<List<BatchModel>>(
          stream: _batchesStream,
          builder: (context, snap) {
            if (snap.hasError) return Text('Could not load batches: ${snap.error}', style: TextStyle(color: AppC.orange, fontSize: 12));
            if (!snap.hasData) return const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Center(child: CircularProgressIndicator()));
            final batches = snap.data!;
            if (batches.isEmpty) return Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('No batch yet', style: TextStyle(color: AppC.muted, fontSize: 12)));
            return AdminReorderList<BatchModel>(
              items: batches,
              inCard: true,
              idOf: (b) => b.id,
              onSave: (list) => _fs.saveOrder('batches', list.map((b) => b.id).toList()),
              contentBuilder: (context, b) => ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                          leading: NetImage(url: b.iconUrl, width: 40, height: 40, fallbackIcon: '📁', radius: 8),
                          title: Text(b.title, style: TextStyle(color: AppC.text, fontSize: 13)),
                          subtitle: Text('\u20b9${b.price} \u00b7 ${b.mockOnly ? 'Mock Test Series' : '${b.videos} videos \u00b7 ${b.pdfs} PDFs'} \u00b7 ${b.hasValidity ? monthsText(b.validityMonths) : 'Lifetime'}', style: TextStyle(color: AppC.muted, fontSize: 11)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(tooltip: 'Edit', padding: const EdgeInsets.all(6), constraints: const BoxConstraints(), icon: Icon(Icons.edit, color: AppC.muted, size: 18), onPressed: () => _editBatch(b)),
                              IconButton(tooltip: 'Delete', padding: const EdgeInsets.all(6), constraints: const BoxConstraints(), icon: Icon(Icons.delete, color: AppC.red, size: 18), onPressed: () => _deleteBatchConfirm(b)),
                            ],
                          ),
                        ),
            );
          },
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Attempts
  // ------------------------------------------------------------------
  Widget _attemptsTab() {
    _attemptsFuture ??= _fs.fetchMockAttempts();
    return FutureBuilder<List<MockTestAttemptModel>>(
      future: _attemptsFuture,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Could not load attempts: ${snap.error}', style: TextStyle(color: AppC.orange, fontSize: 12)),
                TextButton(onPressed: _refreshAttempts, child: const Text('Retry')),
              ],
            ),
          );
        }
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        final attempts = snap.data ?? const <MockTestAttemptModel>[];
        if (attempts.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No mock test attempts yet.', style: TextStyle(color: AppC.muted, fontSize: 12)),
                TextButton.icon(onPressed: _refreshAttempts, icon: const Icon(Icons.refresh, size: 16), label: const Text('Refresh')),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _refreshAttempts(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Latest ${attempts.length} attempts \u2022 only the latest 10 are kept', style: TextStyle(color: AppC.muted, fontSize: 11)),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.refresh, color: AppC.muted, size: 18),
                    onPressed: _refreshAttempts,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ...attempts.map((a) {
                // "SSC CGL > Maths": the exam folder and the subject folder of the test (the title above is the topic).
                final place = [if (a.examName.isNotEmpty) a.examName, if (a.subject.isNotEmpty) a.subject].join(' \u203A ');
                final when = a.submittedAt != null ? DateFormat('d MMM, h:mm a').format(a.submittedAt!) : '';
                final mutedStyle = TextStyle(color: AppC.muted, fontSize: 11);
                return DepthCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    isThreeLine: true,
                    title: Text(a.mockTestTitle.isEmpty ? '(test id: ${a.mockTestId})' : a.mockTestTitle, style: TextStyle(color: AppC.text, fontSize: 13)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (a.studentName.isNotEmpty)
                          Text(a.studentName, style: TextStyle(color: AppC.text, fontSize: 12, fontWeight: FontWeight.w600)),
                        Text(a.studentEmail, style: mutedStyle),
                        if (place.isNotEmpty) Text(place, style: mutedStyle),
                        if (when.isNotEmpty) Text(when, style: mutedStyle),
                      ],
                    ),
                    trailing: Text('${a.score}/${a.total}', style: TextStyle(color: a.total > 0 && a.score >= a.total / 2 ? AppC.green : AppC.orange, fontWeight: FontWeight.bold)),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  // Manual refresh = one new read of the latest 10 attempts.
  void _refreshAttempts() {
    if (!mounted) return;
    setState(() => _attemptsFuture = _fs.fetchMockAttempts());
  }

  // ------------------------------------------------------------------
  // Branding
  // ------------------------------------------------------------------
  Future<void> _pickLogo() async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (img != null && mounted) setState(() => _appLogoFile = File(img.path));
  }

  Future<void> _uploadLogo() async {
    if (_appLogoFile == null || _busy) return;
    setState(() => _busy = true);
    try {
      final url = await _imageUpload.uploadImage(_appLogoFile!);
      await _fs.setAppLogoUrl(url);
      if (mounted) {
        setState(() {
          _brandingStatus = 'Logo updated \u2014 it\u2019ll show across the app instantly.';
          _appLogoFile = null;
        });
      }
    } on ImageUploadNotConfiguredException catch (e) {
      if (mounted) setState(() => _brandingStatus = e.message);
    } catch (e) {
      if (mounted) setState(() => _brandingStatus = 'Logo upload failed: $e \u2014 please try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _saveBrandingText(AppConfigModel current) async {
    try {
      await _fs.setAppConfig(current.copyWith(
        appName: _brandAppNameCtrl.text.trim().isEmpty ? null : _brandAppNameCtrl.text.trim(),
        tagline: _brandTaglineCtrl.text.trim().isEmpty ? null : _brandTaglineCtrl.text.trim(),
        upiId: _brandUpiCtrl.text.trim().isEmpty ? null : _brandUpiCtrl.text.trim(),
        telegramUrl: _brandTelegramCtrl.text.trim().isEmpty ? null : _brandTelegramCtrl.text.trim(),
        paymentTelegramUrl: _brandPaymentTelegramCtrl.text.trim().isEmpty ? null : _brandPaymentTelegramCtrl.text.trim(),
        paymentEmail: _brandPaymentEmailCtrl.text.trim().isEmpty ? null : _brandPaymentEmailCtrl.text.trim(),
        whatsappUrl: _brandWhatsappCtrl.text.trim().isEmpty ? null : _brandWhatsappCtrl.text.trim(),
        youtubeUrl: _brandYoutubeCtrl.text.trim().isEmpty ? null : _brandYoutubeCtrl.text.trim(),
      ));
      _snack('Saved \u2014 it shows up across the whole app right away');
    } catch (e) {
      _snack('Save failed: $e');
    }
  }

  Widget _brandingTab() {
    return StreamBuilder<AppConfigModel>(
      stream: _configStream,
      builder: (context, snap) {
        final cfg = snap.data ?? const AppConfigModel();
        // Prefill the editable text fields exactly once (first snapshot),
        // so the admin's own typing isn't overwritten on every live update.
        if (!_brandFieldsLoaded && snap.hasData) {
          _brandAppNameCtrl.text = cfg.appName;
          _brandTaglineCtrl.text = cfg.tagline;
          _brandUpiCtrl.text = cfg.upiId;
          _brandTelegramCtrl.text = cfg.telegramUrl;
          _brandPaymentTelegramCtrl.text = cfg.paymentTelegramUrl;
          _brandPaymentEmailCtrl.text = cfg.paymentEmail;
          _brandWhatsappCtrl.text = cfg.whatsappUrl;
          _brandYoutubeCtrl.text = cfg.youtubeUrl;
          _brandFieldsLoaded = true;
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('App logo (shown on splash screen + home header)', style: TextStyle(color: AppC.muted, fontSize: 12)),
            const SizedBox(height: 12),
            Row(children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: _appLogoFile != null
                    ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.file(_appLogoFile!, fit: BoxFit.cover))
                    : (cfg.logoUrl != null
                        ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(cfg.logoUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.school)))
                        : Image.asset('assets/logo.png', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.school))),
              ),
              const SizedBox(width: 14),
              Expanded(child: OutlinedButton.icon(onPressed: _pickLogo, icon: const Icon(Icons.upload, size: 16), label: const Text('Choose new logo'))),
            ]),
            if (_brandingStatus != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_brandingStatus!, style: TextStyle(color: AppC.orange, fontSize: 12))),
            const SizedBox(height: 10),
            ElevatedButton(onPressed: (_appLogoFile == null || _busy) ? null : _uploadLogo, child: const Text('Save logo')),
            Divider(color: AppC.divider, height: 34),
            Text('App name, tagline, UPI ID & social links', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14)),
            Text('Changes show up in the whole app right away \u2014 no rebuild needed. Double-check the UPI ID: students pay to it.', style: TextStyle(color: AppC.muted, fontSize: 11)),
            const SizedBox(height: 10),
            TextField(controller: _brandAppNameCtrl, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'App name', labelStyle: TextStyle(color: AppC.muted))),
            TextField(controller: _brandTaglineCtrl, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Tagline', labelStyle: TextStyle(color: AppC.muted))),
            TextField(controller: _brandUpiCtrl, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'UPI ID', labelStyle: TextStyle(color: AppC.muted))),
            TextField(controller: _brandTelegramCtrl, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Telegram URL', helperText: 'Official channel — shown on Home', labelStyle: TextStyle(color: AppC.muted), helperStyle: TextStyle(color: AppC.muted, fontSize: 11))),
            TextField(controller: _brandPaymentTelegramCtrl, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Payment Telegram URL', helperText: 'Where students send their payment screenshot (can be different from above)', labelStyle: TextStyle(color: AppC.muted), helperStyle: TextStyle(color: AppC.muted, fontSize: 11))),
            TextField(controller: _brandPaymentEmailCtrl, keyboardType: TextInputType.emailAddress, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Payment Gmail', helperText: 'Students without Telegram email their payment screenshot here', labelStyle: TextStyle(color: AppC.muted), helperStyle: TextStyle(color: AppC.muted, fontSize: 11))),
            TextField(controller: _brandWhatsappCtrl, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'WhatsApp URL', labelStyle: TextStyle(color: AppC.muted))),
            TextField(controller: _brandYoutubeCtrl, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'YouTube URL', labelStyle: TextStyle(color: AppC.muted))),
            const SizedBox(height: 10),
            ElevatedButton(onPressed: () => _saveBrandingText(cfg), child: const Text('Save')),
            Divider(color: AppC.divider, height: 34),
            _homeOrderSection(cfg),
          ],
        );
      },
    );
  }

  // Home screen sections: drag / arrows to set the order students see.
  Widget _homeOrderSection(AppConfigModel cfg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Home screen sections order', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14)),
        Text('Drag the handle or tap the arrows. Students see the new order on Home right away \u2014 no rebuild needed.', style: TextStyle(color: AppC.muted, fontSize: 11)),
        const SizedBox(height: 10),
        AdminReorderList<String>(
          items: cfg.homeOrder,
          inCard: true,
          idOf: (id) => id,
          onSave: (list) => _fs.setHomeSectionOrder(list),
          contentBuilder: (context, id) => ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: Text(kHomeSectionTitles[id] ?? id, style: TextStyle(color: AppC.text, fontSize: 13)),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () async {
              try {
                await _fs.setHomeSectionOrder(List<String>.of(kHomeSectionIds));
                _snack('Order reset to default');
              } catch (e) {
                _snack('Reset failed: $e');
              }
            },
            icon: Icon(Icons.restart_alt, size: 18, color: AppC.accent),
            label: Text('Reset to default order', style: TextStyle(color: AppC.accent, fontSize: 12)),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Banners
  // ------------------------------------------------------------------
  Future<void> _pickBannerImage() async {
    // maxWidth: a 16:9 banner needs only 1280 x 720. Phone / AI pictures are often 5000+ px wide (1.5 MB) - shrink them here.
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1280);
    if (img != null && mounted) setState(() => _bannerImageFile = File(img.path));
  }

  Future<void> _uploadBanner() async {
    if (_bannerImageFile == null || _busy) return;
    setState(() => _busy = true);
    try {
      final url = await _imageUpload.uploadImage(_bannerImageFile!);
      // A banner linked to a batch opens that batch's payment page, so the
      // external link is not saved in that case.
      final batchId = _selectedBannerBatch;
      await _fs.addBanner(
        url,
        linkUrl: (batchId != null || _bannerLinkCtrl.text.trim().isEmpty) ? null : _bannerLinkCtrl.text.trim(),
        batchId: batchId,
      );
      if (mounted) {
        setState(() {
          _bannerStatus = 'Banner added \u2014 it shows on the Home screen right away.';
          _bannerImageFile = null;
          _selectedBannerBatch = null;
          _bannerLinkCtrl.clear();
        });
      }
    } on ImageUploadNotConfiguredException catch (e) {
      if (mounted) setState(() => _bannerStatus = e.message);
    } catch (e) {
      if (mounted) setState(() => _bannerStatus = 'Banner upload failed: $e \u2014 please try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _deleteBannerConfirm(BannerModel b) async {
    final ok = await _confirm('Delete banner?', 'This banner will be removed from the Home screen slider.');
    if (!ok) return;
    try {
      await _fs.deleteBanner(b.id);
      _snack('Banner deleted');
    } catch (e) {
      _snack('Delete failed: $e');
    }
  }

  Widget _bannersTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Home Screen \u2014 auto-scroll banner slider', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 4),
        Text(
          '16:9 landscape images look best (for example 1280\u00d7720). A new banner shows on the Home screen right away, no rebuild needed.',
          style: TextStyle(color: AppC.muted, fontSize: 11),
        ),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: _pickBannerImage,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              decoration: BoxDecoration(color: AppC.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppC.line2)),
              child: _bannerImageFile != null
                  ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(_bannerImageFile!, fit: BoxFit.cover))
                  : Center(child: Icon(Icons.add_photo_alternate, color: AppC.muted, size: 32)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: _pickBannerImage, icon: const Icon(Icons.upload, size: 16), label: const Text('Choose 16:9 image from phone')),
        const SizedBox(height: 10),
        StreamBuilder<List<BatchModel>>(
          stream: _batchesStream,
          builder: (context, bSnap) {
            final batches = bSnap.data ?? <BatchModel>[];
            // If the chosen batch was deleted meanwhile, fall back to "none".
            final value = batches.any((b) => b.id == _selectedBannerBatch) ? _selectedBannerBatch : null;
            return DropdownButton<String?>(
              value: value,
              dropdownColor: AppC.card,
              isExpanded: true,
              hint: Text('Link to a paid batch (optional) \u2014 shows "Pay & Get"', style: TextStyle(color: AppC.muted, fontSize: 13)),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text('No batch (use link below)', style: TextStyle(color: AppC.text))),
                ...batches.map((b) => DropdownMenuItem<String?>(value: b.id, child: Text(b.title, style: TextStyle(color: AppC.text)))),
              ],
              onChanged: (v) => setState(() => _selectedBannerBatch = v),
            );
          },
        ),
        if (_selectedBannerBatch == null)
          TextField(
            controller: _bannerLinkCtrl,
            style: TextStyle(color: AppC.text),
            decoration: InputDecoration(labelText: 'Link (optional \u2014 opens when the banner is tapped)', labelStyle: TextStyle(color: AppC.muted)),
          )
        else
          Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Tapping this banner opens the batch\u2019s payment page ("Pay & Get").', style: TextStyle(color: AppC.muted, fontSize: 11)),
          ),
        if (_bannerStatus != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_bannerStatus!, style: TextStyle(color: AppC.orange, fontSize: 12))),
        const SizedBox(height: 10),
        ElevatedButton(onPressed: (_bannerImageFile == null || _busy) ? null : _uploadBanner, child: const Text('Add banner')),
        Divider(color: AppC.divider, height: 34),
        Text('Current banners', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        StreamBuilder<List<BatchModel>>(
          stream: _batchesStream,
          builder: (context, bSnap) => StreamBuilder<List<BannerModel>>(
          stream: _bannersStream,
          builder: (context, snap) {
            final batchTitles = {for (final b in bSnap.data ?? <BatchModel>[]) b.id: b.title};
            if (snap.hasError) return Text('Could not load banners: ${snap.error}', style: TextStyle(color: AppC.orange, fontSize: 12));
            if (!snap.hasData) return const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Center(child: CircularProgressIndicator()));
            final banners = snap.data!;
            if (banners.isEmpty) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('No banner yet \u2014 add one above.', style: TextStyle(color: AppC.muted, fontSize: 12)),
              );
            }
            return AdminReorderList<BannerModel>(
              items: banners,
              inCard: true,
              idOf: (b) => b.id,
              onSave: (list) => _fs.saveOrder('banners', list.map((b) => b.id).toList()),
              contentBuilder: (context, b) => ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                          leading: NetImage(url: b.imageUrl, width: 64, height: 36, fallbackIcon: '🖼️', radius: 6),
                          title: Text(
                            b.batchId != null ? 'Pay & Get \u2192 ${batchTitles[b.batchId] ?? 'batch (deleted?)'}' : (b.linkUrl ?? '(no link)'),
                            style: TextStyle(color: AppC.text, fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(tooltip: 'Delete', padding: const EdgeInsets.all(6), constraints: const BoxConstraints(), icon: Icon(Icons.delete, color: AppC.red, size: 18), onPressed: () => _deleteBannerConfirm(b)),
                        ),
            );
          },
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Notify
  // ------------------------------------------------------------------
  Future<void> _sendNotification() async {
    final title = _notifyTitleCtrl.text.trim();
    final body = _notifyBodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      _snack('Please enter both a title and a message.');
      return;
    }
    try {
      await _fs.sendNotification(title, body, topic: _notifyTopic).timeout(const Duration(seconds: 12));
      _notifyTitleCtrl.clear();
      _notifyBodyCtrl.clear();
      _snack('Saved \u2014 students\u2019 phones will get the push notification shortly. / सेव हो गया \u2014 छात्रों के फ़ोन पर पुश नोटिफ़िकेशन जल्द पहुँच जाएगा।');
    } catch (e) {
      _snack('Could not send: $e');
    }
  }

  Widget _notifyTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Send a notification to students\u2019 phones', style: TextStyle(color: AppC.muted, fontSize: 12)),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _notifyTopic,
          dropdownColor: AppC.card,
          style: TextStyle(color: AppC.text),
          decoration: InputDecoration(labelText: 'Send to / किसे भेजें', labelStyle: TextStyle(color: AppC.muted)),
          items: [
            const DropdownMenuItem(value: '', child: Text('All students / सभी छात्र')),
            for (final g in kExamTopics) DropdownMenuItem(value: g.id, child: Text('${g.emoji} ${g.en} students')),
          ],
          onChanged: (v) => setState(() => _notifyTopic = v ?? ''),
        ),
        const SizedBox(height: 6),
        TextField(controller: _notifyTitleCtrl, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Notification title', labelStyle: TextStyle(color: AppC.muted))),
        TextField(controller: _notifyBodyCtrl, maxLines: 3, style: TextStyle(color: AppC.text), decoration: InputDecoration(labelText: 'Message', labelStyle: TextStyle(color: AppC.muted))),
        const SizedBox(height: 10),
        ElevatedButton(
          onPressed: _sendNotification,
          child: Text(_notifyTopic.isEmpty ? 'Send to all students' : 'Send to ${examLabelForTopic(_notifyTopic) ?? 'selected'} students'),
        ),
        const SizedBox(height: 10),
        Text(
          'It appears in the app\u2019s Notifications list straight away. The push to phones is sent automatically by the free GitHub automation. / फ़ोन पर पुश नोटिफ़िकेशन फ्री GitHub ऑटोमेशन अपने आप भेजता है।',
          style: TextStyle(color: AppC.muted, fontSize: 11),
        ),
      ],
    );
  }
}
