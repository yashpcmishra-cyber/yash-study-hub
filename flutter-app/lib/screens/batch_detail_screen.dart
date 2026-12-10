import 'dart:async';
import 'package:flutter/material.dart';
import '../services/share_service.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/firestore_service.dart';
import '../models/models.dart';
import '../utils/open_link.dart';
import '../widgets/net_image.dart';
import '../widgets/state_views.dart';
import 'mock_test_attempt_screen.dart';
import 'pdf_viewer_screen.dart';
import 'video_player_screen.dart';
import '../app_colors.dart';

class BatchDetailScreen extends StatefulWidget {
  final BatchModel batch;
  const BatchDetailScreen({super.key, required this.batch});

  @override
  State<BatchDetailScreen> createState() => _BatchDetailScreenState();
}

class _BatchDetailScreenState extends State<BatchDetailScreen> {
  final _fs = FirestoreService();
  late final Stream<AppConfigModel> _cfgStream = _fs.streamAppConfig();
  late final Stream<List<VideoFolderModel>> _videoFoldersStream = _fs.streamVideoFolders(widget.batch.id, cache: true);
  late final Stream<List<PdfFolderModel>> _pdfFoldersStream = _fs.streamFolders(type: 'batch', batchId: widget.batch.id, cache: true);
  late final Stream<List<MockTestFolderModel>> _mockFoldersStream = _fs.streamMockFoldersForBatch(widget.batch.id, cache: true);

  bool _checked = false;
  bool _unlocked = false;
  bool _busy = false;
  bool _pending = false;
  bool _showBackup = false;
  String? _loadError;
  bool _expired = false;
  DateTime? _expiresAt;
  String _name = '';
  String _email = '';
  String _savedUtr = '';
  int? _lastRevokedAtMs;
  final _utrController = TextEditingController();
  String? _checkMsg;

  String _prefKey(String prefix) {
    final em = _email.trim().toLowerCase();
    return '$prefix${em.isNotEmpty ? '${em}_' : ''}${widget.batch.id}';
  }

  @override
  void initState() {
    super.initState();
    _loadEmailAndCheck();
  }

  @override
  void dispose() {
    _utrController.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<AccessCheck> _evaluateAccess(SharedPreferences prefs, String savedCode) async {
    final res = await _fs.checkAccess(_email, widget.batch.id, savedCode);
    final pk = _prefKey('pend_');
    final uk = _prefKey('utr_');
    final rk = _prefKey('revSeen_');
    if (res.granted || res.expired) {
      await prefs.remove(pk);
      await prefs.remove(uk);
      return res;
    }
    if (res.revoked) {
      final hasPend = (prefs.getString(pk) ?? '').isNotEmpty;
      final rt = res.revokedAtMs ?? 0;
      final rs = rt > 0 ? rt.toString() : '';
      final prevR = prefs.getString(rk) ?? '';
      if (hasPend && rs.isNotEmpty && rs == prevR) {
        return AccessCheck(revokedAtMs: rt);
      }
      if (rs.isNotEmpty) await prefs.setString(rk, rs);
      if (hasPend) {
        await prefs.remove(pk);
        await prefs.remove(uk);
      }
      return res;
    }
    return res;
  }

  Future<void> _loadEmailAndCheck() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      _email = (user?.email ?? '').trim();
      final profile = user != null ? await FirestoreService().getStudentProfile(user.uid) : null;
      _name = profile?.name ?? '';
      final prefs = await SharedPreferences.getInstance();
      final savedCode = prefs.getString('access_code_${widget.batch.id}') ?? '';
      if (_email.isNotEmpty) {
        final res = await _evaluateAccess(prefs, savedCode);
        if (!mounted) return;
        final isPend = !res.granted && !res.expired && (prefs.getString(_prefKey('pend_')) ?? '').isNotEmpty;
        final savedUtr = prefs.getString(_prefKey('utr_')) ?? '';
        setState(() {
          _unlocked = res.granted;
          _expired = res.expired;
          _expiresAt = res.expiresAt;
          _pending = isPend;
          _savedUtr = savedUtr;
          _lastRevokedAtMs = res.revokedAtMs;
          _checked = true;
          _loadError = null;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _checked = true;
          _loadError = null;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checked = true;
        _loadError = "Couldn't check your access. Please check your internet connection and try again.";
      });
    }
  }

  Future<void> _resetPending() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey('pend_'));
    await prefs.remove(_prefKey('utr_'));
    _utrController.clear();
    if (!mounted) return;
    setState(() {
      _pending = false;
      _savedUtr = '';
      _checkMsg = null;
    });
  }

  Future<void> _submitPayment() async {
    if (_busy) return;
    final utr = _utrController.text.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^\d{4}$').hasMatch(utr)) {
      setState(() => _checkMsg = 'Please enter the last 4 digits of your UPI Ref / UTR / Transaction ID. / कृपया UPI Ref / UTR / Transaction ID के आखिरी 4 अंक डालें।');
      return;
    }
    if (_email.isEmpty) {
      setState(() => _checkMsg = 'Please log in again — your account email could not be read. / कृपया दोबारा लॉगिन करें।');
      return;
    }
    setState(() {
      _busy = true;
      _checkMsg = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedCode = prefs.getString('access_code_${widget.batch.id}') ?? '';
      final res = await _evaluateAccess(prefs, savedCode);
      if (!mounted) return;
      if (res.granted) {
        setState(() {
          _unlocked = true;
          _expired = false;
          _expiresAt = res.expiresAt;
          _pending = false;
          _busy = false;
        });
        return;
      }
      final rt = res.revokedAtMs ?? _lastRevokedAtMs;
      if (rt != null && rt > 0) {
        await prefs.setString(_prefKey('revSeen_'), rt.toString());
      }
      try {
        await _fs
            .submitAccessRequest(_email, widget.batch.id, widget.batch.title, phone: 'UTR-$utr', name: _name)
            .timeout(const Duration(seconds: 12));
      } on TimeoutException {
        _snack('Request saved — it will be sent as soon as you are back online. / रिक्वेस्ट सेव हो गई।');
      }
      await prefs.setString(_prefKey('pend_'), '1');
      await prefs.setString(_prefKey('utr_'), utr);
      if (!mounted) return;
      setState(() {
        _pending = true;
        _savedUtr = utr;
        _busy = false;
        _checkMsg = null;
      });
      _snack('Submitted! Admin will verify shortly. / सत्यापन के लिए भेज दिया गया!');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _checkMsg = 'Something went wrong. Please check your internet connection and try again.';
      });
    }
  }

  Future<void> _checkStatus() async {
    if (_busy || _email.isEmpty) return;
    setState(() {
      _busy = true;
      _checkMsg = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedCode = prefs.getString('access_code_${widget.batch.id}') ?? '';
      final res = await _evaluateAccess(prefs, savedCode);
      if (!mounted) return;
      if (res.granted) {
        setState(() {
          _unlocked = true;
          _expired = false;
          _expiresAt = res.expiresAt;
          _pending = false;
          _busy = false;
        });
        return;
      }
      if (res.revoked) {
        _utrController.clear();
        setState(() {
          _pending = false;
          _savedUtr = '';
          _lastRevokedAtMs = res.revokedAtMs;
          _busy = false;
          _checkMsg = 'Your previous request was not verified or access was revoked. Please verify your payment and submit again. / पिछली रिक्वेस्ट सत्यापित नहीं हुई या एक्सेस वापस ले लिया गया। कृपया भुगतान जाँचकर दोबारा भेजें।';
        });
        return;
      }
      if (res.expired) {
        _utrController.clear();
        setState(() {
          _pending = false;
          _savedUtr = '';
          _expired = true;
          _expiresAt = res.expiresAt;
          _busy = false;
          _checkMsg = 'Your access has expired. Please pay again above to renew. / आपका एक्सेस खत्म हो गया। रिन्यू करने के लिए ऊपर दोबारा भुगतान करें।';
        });
        return;
      }
      setState(() {
        _busy = false;
        _checkMsg = 'Verification is still pending. Once Admin approves, it will unlock automatically. / सत्यापन अभी लंबित है — Admin के स्वीकृत करते ही बैच अपने आप खुल जाएगा।';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _checkMsg = 'Something went wrong. Please check your internet connection and try again.';
      });
    }
  }

  Future<void> _copyUpiId(AppConfigModel cfg) async {
    await Clipboard.setData(ClipboardData(text: cfg.upiId.trim()));
    _snack('UPI ID copied! Paste it in your payment app and pay \u20b9${widget.batch.price}. / UPI ID कॉपी हो गई!');
  }

  Future<void> _emailScreenshot(AppConfigModel cfg) async {
    final utr = _utrController.text.trim().isNotEmpty ? _utrController.text.trim() : _savedUtr;
    final subject = 'Payment screenshot - ${widget.batch.title}';
    final body = 'Hello Admin,\n\n'
        'I have paid for this batch. My payment screenshot is attached.\n\n'
        'Batch: ${widget.batch.title}\n'
        'Amount: \u20b9${widget.batch.price}\n'
        'Name: ${_name.isNotEmpty ? _name : '-'}\n'
        'Email (app account): $_email\n'
        'Last 4 digits of UTR: ${utr.isNotEmpty ? utr : '-'}\n\n'
        'Please verify and unlock my batch. Thank you.';
    final url = 'mailto:${cfg.paymentEmail}?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}';
    await openExternalLink(context, url);
  }

  Widget _unlockStep(String number, String en, String hi, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppC.gold, shape: BoxShape.circle),
            child: Text(number, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(en, style: TextStyle(color: AppC.text, fontSize: 13)),
                const SizedBox(height: 2),
                Text(hi, style: TextStyle(color: AppC.muted, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (!_checked) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_loadError != null && !_unlocked) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off, color: AppC.text38, size: 36),
              const SizedBox(height: 10),
              Text(_loadError!, textAlign: TextAlign.center, style: TextStyle(color: AppC.text54)),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _checked = false;
                    _loadError = null;
                  });
                  _loadEmailAndCheck();
                },
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    } else if (_unlocked) {
      body = _unlockedContent();
    } else {
      body = _lockedContent();
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.batch.title),
        actions: [ShareButton(onPressed: () => ShareService.paidBatch(context, widget.batch.title))],
      ),
      body: body,
    );
  }

  Widget _lockedContent() {
    final utrReady = _utrController.text.replaceAll(RegExp(r'\D'), '').length == 4;
    return StreamBuilder<AppConfigModel>(
      stream: _cfgStream,
      builder: (context, cfgSnap) {
        final cfg = cfgSnap.data ?? const AppConfigModel();
        return Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🔒', style: TextStyle(fontSize: 40)),
                const SizedBox(height: 10),
                Text('This batch is locked', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 16)),
                Text('यह बैच लॉक है', style: TextStyle(color: AppC.muted, fontSize: 13)),
                if (_expired) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppC.orangeWash,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppC.orange),
                    ),
                    child: Text(
                      _expiresAt != null
                          ? '⏰ Your access ended on ${DateFormat('d MMM yyyy').format(_expiresAt!)}. Renew below to unlock again. / आपका एक्सेस ${DateFormat('d MMM yyyy').format(_expiresAt!)} को खत्म हो गया। दोबारा अनलॉक करने के लिए नीचे रिन्यू करें।'
                          : '⏰ Your access to this batch has ended. Renew below to unlock again. / इस बैच का आपका एक्सेस खत्म हो गया। दोबारा अनलॉक करने के लिए नीचे रिन्यू करें।',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppC.orange, fontSize: 12.5),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Amount to pay / भुगतान की राशि: ₹${widget.batch.price}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 16),
                ),
                if (widget.batch.hasValidity)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      'Validity / वैधता: ${monthsText(widget.batch.validityMonths)}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppC.text70, fontSize: 13),
                    ),
                  ),
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _copyUpiId(cfg),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppC.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppC.accent, width: 1),
                    ),
                    child: Column(children: [
                      Text('UPI ID \u00b7 tap to copy / कॉपी करने के लिए टैप करें', textAlign: TextAlign.center, style: TextStyle(color: AppC.muted, fontSize: 11)),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(cfg.upiId.trim(), style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 15)),
                          const SizedBox(width: 6),
                          const Text('📋', style: TextStyle(fontSize: 14)),
                        ],
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                if (!_pending) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppC.accent.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppC.accent, width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Last 4 Digits of UPI Ref / UTR / Transaction ID',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w800, fontSize: 13.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'पेमेंट रसीद के UPI Ref / UTR / Transaction ID के आखिरी 4 अंक डालें',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppC.muted, fontSize: 11.5),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: 190,
                          child: TextField(
                            controller: _utrController,
                            keyboardType: TextInputType.number,
                            maxLength: 4,
                            textAlign: TextAlign.center,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                            onChanged: (_) => setState(() {}),
                            style: TextStyle(color: AppC.text, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 7),
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: 'Enter 4 digits',
                              hintStyle: TextStyle(color: AppC.muted.withValues(alpha: 0.55), fontSize: 13.5, fontWeight: FontWeight.w500, letterSpacing: 0),
                              filled: true,
                              fillColor: AppC.bg,
                              contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: BorderSide(color: AppC.accent, width: 1.8),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: BorderSide(color: AppC.accent, width: 2.2),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _busy ? null : _submitPayment,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: utrReady ? const Color(0xFF16A34A) : AppC.card,
                        foregroundColor: utrReady ? Colors.white : AppC.muted,
                        elevation: utrReady ? 3 : 0,
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                          side: BorderSide(color: utrReady ? const Color(0xFF16A34A) : AppC.divider, width: 1.5),
                        ),
                      ),
                      child: _busy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Column(
                              children: [
                                Text('I Have Paid · Submit for Verification', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                                SizedBox(height: 1),
                                Text('मैंने भुगतान कर दिया है · सत्यापन के लिए भेजें', style: TextStyle(fontSize: 11)),
                              ],
                            ),
                    ),
                  ),
                ] else ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFF59E0B), width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Text('⏳ Verification Pending / सत्यापन लंबित है', style: TextStyle(color: AppC.orange, fontWeight: FontWeight.w800, fontSize: 14)),
                        const SizedBox(height: 5),
                        Text(
                          '₹${widget.batch.price} payment sent for verification${_savedUtr.isNotEmpty ? ' (Ref: ...$_savedUtr)' : ''}.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppC.text, fontSize: 12.5),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _busy ? null : _checkStatus,
                                child: _busy
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Text('Check Status / स्टेटस देखें', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: _busy ? null : _resetPending,
                              child: const Text('Pay again', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                if (_checkMsg != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_checkMsg!, textAlign: TextAlign.center, style: TextStyle(color: AppC.orange, fontSize: 12)),
                  ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('How to unlock / अनलॉक कैसे करें', style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 13.5)),
                      const SizedBox(height: 10),
                      _unlockStep('1', 'Copy UPI ID above and pay ₹${widget.batch.price}.', 'ऊपर UPI ID कॉपी करके ₹${widget.batch.price} भुगतान करें।'),
                      _unlockStep('2', 'Enter last 4 digits of UPI Ref / UTR / Transaction ID and tap "I Have Paid".', 'UPI Ref / UTR / Transaction ID के आखिरी 4 अंक डालें और "मैंने भुगतान कर दिया है" दबाएँ।'),
                      _unlockStep('3', 'Batch unlocks automatically after Admin verifies.', 'Admin के सत्यापन के बाद बैच अपने आप अनलॉक हो जाएगा।', isLast: true),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    children: [
                      Icon(Icons.person, color: AppC.accent, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_name.isNotEmpty ? _name : 'Student', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13)),
                            Text(_email, style: TextStyle(color: AppC.muted, fontSize: 11.5)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _showBackup = !_showBackup),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppC.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppC.divider),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Having trouble? Send screenshot (Optional)', style: TextStyle(color: AppC.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                        Icon(_showBackup ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: AppC.muted, size: 18),
                      ],
                    ),
                  ),
                ),
                if (_showBackup) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => openExternalLink(context, cfg.paymentTelegramUrl),
                          icon: const Icon(Icons.send, size: 18),
                          label: const Text('Telegram\nTelegram पर भेजें', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppC.telegram,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _emailScreenshot(cfg),
                          icon: const Icon(Icons.email_outlined, size: 18),
                          label: const Text('Gmail\nGmail पर भेजें', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFEA4335),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'No Telegram? Email it to / Telegram नहीं है तो ईमेल करें:\n${cfg.paymentEmail}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppC.muted, fontSize: 11),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // "Valid till 24 Sep 2026 · 12 days left" under "Access granted". Turns
  // orange (with a renew hint) in the last 7 days.
  Widget _validityLine() {
    final exp = _expiresAt!;
    final daysLeft = exp.difference(DateTime.now()).inDays;
    final soon = daysLeft <= 7;
    final left = daysLeft <= 0 ? 'ends today' : (daysLeft == 1 ? '1 day left' : '$daysLeft days left');
    final date = DateFormat('d MMM yyyy').format(exp);
    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 21),
      child: Text(
        soon ? 'Valid till $date \u00b7 $left \u2014 contact admin to renew / रिन्यू के लिए एडमिन से बात करें' : 'Valid till $date \u00b7 $left',
        style: TextStyle(color: soon ? AppC.orange : AppC.muted, fontSize: 11.5),
      ),
    );
  }

  Widget _unlockedContent() {
    return DefaultTabController(
      length: widget.batch.mockOnly ? 1 : 3,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [Text('✅', style: TextStyle(fontSize: 15)), SizedBox(width: 6), Text('Access granted', style: TextStyle(color: AppC.greenDeep))]),
                  if (_expiresAt != null) _validityLine(),
                ],
              ),
            ),
          ),
          TabBar(
            indicatorColor: AppC.accent,
            labelColor: AppC.accent,
            unselectedLabelColor: AppC.muted,
            tabs: [
              if (!widget.batch.mockOnly) ...[const Tab(text: 'Videos'), const Tab(text: 'PDFs')],
              const Tab(text: 'Mocks'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                if (!widget.batch.mockOnly) ...[
                StreamBuilder<List<VideoFolderModel>>(
                  stream: _videoFoldersStream,
                  builder: (context, folderSnap) {
                    if (folderSnap.hasError) return ErrorView(error: folderSnap.error);
                    if (!folderSnap.hasData) return const LoadingView();
                    final folders = folderSnap.data!;
                    if (folders.isEmpty) return const EmptyView('No video folder in this batch yet');
                    return ListView(
                      children: folders
                          .map((f) => ExpansionTile(
                                iconColor: AppC.accent,
                                collapsedIconColor: AppC.muted,
                                leading: const Text('📁', style: TextStyle(fontSize: 20)),
                                title: Text(f.name, style: TextStyle(color: AppC.text)),
                                children: [
                                  StreamBuilder<List<VideoModel>>(
                                    stream: _fs.streamVideosInFolder(f.id, cache: true),
                                    builder: (context, videoSnap) {
                                      if (videoSnap.hasError) return Padding(padding: EdgeInsets.all(12), child: Text("Couldn't load videos.", style: TextStyle(color: AppC.muted, fontSize: 12)));
                                      if (!videoSnap.hasData) return const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))));
                                      final videos = videoSnap.data!;
                                      if (videos.isEmpty) return Padding(padding: EdgeInsets.all(12), child: Text('Empty', style: TextStyle(color: AppC.muted, fontSize: 12)));
                                      return Column(
                                        children: videos
                                            .map((v) => ListTile(
                                                  dense: true,
                                                  leading: NetImage(url: v.thumbUrl, width: 56, height: 34, fallbackIcon: '🎬', radius: 6),
                                                  title: Text(v.title, style: TextStyle(color: AppC.text, fontSize: 13)),
                                                  onTap: () => Navigator.of(context).push(
                                                    MaterialPageRoute(builder: (_) => VideoPlayerScreen(youtubeUrl: v.youtubeLink, title: v.title, allowExternalOpen: false)),
                                                  ),
                                                ))
                                            .toList(),
                                      );
                                    },
                                  ),
                                ],
                              ))
                          .toList(),
                    );
                  },
                ),
                StreamBuilder<List<PdfFolderModel>>(
                  stream: _pdfFoldersStream,
                  builder: (context, folderSnap) {
                    if (folderSnap.hasError) return ErrorView(error: folderSnap.error);
                    if (!folderSnap.hasData) return const LoadingView();
                    final folders = folderSnap.data!;
                    if (folders.isEmpty) return const EmptyView('No PDF folder in this batch yet');
                    return ListView(
                      children: folders
                          .map((f) => ExpansionTile(
                                iconColor: AppC.accent,
                                collapsedIconColor: AppC.muted,
                                leading: const Text('📁', style: TextStyle(fontSize: 20)),
                                title: Text(f.name, style: TextStyle(color: AppC.text)),
                                children: [
                                  StreamBuilder<List<PdfModel>>(
                                    stream: _fs.streamPdfsInFolder(f.id, cache: true),
                                    builder: (context, pdfSnap) {
                                      if (pdfSnap.hasError) return Padding(padding: EdgeInsets.all(12), child: Text("Couldn't load PDFs.", style: TextStyle(color: AppC.muted, fontSize: 12)));
                                      if (!pdfSnap.hasData) return const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))));
                                      final pdfs = pdfSnap.data!;
                                      if (pdfs.isEmpty) return Padding(padding: EdgeInsets.all(12), child: Text('Empty', style: TextStyle(color: AppC.muted, fontSize: 12)));
                                      return Column(
                                        children: pdfs
                                            .map((p) => ListTile(
                                                  dense: true,
                                                  leading: NetImage(url: p.iconUrl, width: 34, height: 34, fallbackIcon: '📄', radius: 6),
                                                  title: Text(p.title, style: TextStyle(color: AppC.text, fontSize: 13)),
                                                  onTap: () => openPdfInApp(context, link: p.driveLink, title: p.title, allowExternalOpen: false),
                                                ))
                                            .toList(),
                                      );
                                    },
                                  ),
                                ],
                              ))
                          .toList(),
                    );
                  },
                ),
                ],
                _mocksTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mockTestTile(MockTestModel t) {
    return ListTile(
      dense: true,
      leading: const Text('📝', style: TextStyle(fontSize: 18)),
      title: Text(t.title, style: TextStyle(color: AppC.text, fontSize: 13)),
      subtitle: Text(
        '${t.questions.length} questions \u2022 ${t.durationMinutes > 0 ? '${t.durationMinutes} min' : 'No timer'}',
        style: TextStyle(color: AppC.muted, fontSize: 11),
      ),
      trailing: Icon(Icons.chevron_right, color: AppC.muted),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MockTestAttemptScreen(test: t))),
    );
  }

  // Subject folders (if any) first, then the tests without a subject.
  List<Widget> _mockSubjectTiles(List<MockTestModel> tests, double indent) {
    final split = groupMockTestsBySubject(tests);
    return [
      ...split.groups.map((g) => ExpansionTile(
            iconColor: AppC.accent,
            collapsedIconColor: AppC.muted,
            tilePadding: EdgeInsets.only(left: indent, right: 16),
            leading: const Text('📚', style: TextStyle(fontSize: 18)),
            title: Text(g.name, style: TextStyle(color: AppC.text, fontSize: 14)),
            subtitle: Text('${g.tests.length} ${g.tests.length == 1 ? 'test' : 'tests'}', style: TextStyle(color: AppC.muted, fontSize: 11)),
            children: g.tests.map(_mockTestTile).toList(),
          )),
      ...split.ungrouped.map(_mockTestTile),
    ];
  }

  // Mock test folders added to this paid batch. Tapping a test opens the
  // same exam screen as the free Mock Tests.
  Widget _mocksTab() {
    return StreamBuilder<List<MockTestFolderModel>>(
      stream: _mockFoldersStream,
      builder: (context, folderSnap) {
        if (folderSnap.hasError) return ErrorView(error: folderSnap.error);
        if (!folderSnap.hasData) return const LoadingView();
        final folders = folderSnap.data!;
        if (folders.isEmpty) return const EmptyView('No mock test folder in this batch yet');
        return ListView(
          children: folders
              .map((f) => ExpansionTile(
                    iconColor: AppC.accent,
                    collapsedIconColor: AppC.muted,
                    leading: const Text('📝', style: TextStyle(fontSize: 20)),
                    title: Text(f.examName, style: TextStyle(color: AppC.text)),
                    children: [
                      StreamBuilder<List<MockTestModel>>(
                        stream: _fs.streamMockTests(f.id, cache: true),
                        builder: (context, testSnap) {
                          if (testSnap.hasError) return Padding(padding: EdgeInsets.all(12), child: Text("Couldn't load tests.", style: TextStyle(color: AppC.muted, fontSize: 12)));
                          if (!testSnap.hasData) return const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))));
                          final tests = testSnap.data!;
                          if (tests.isEmpty) return Padding(padding: EdgeInsets.all(12), child: Text('Empty', style: TextStyle(color: AppC.muted, fontSize: 12)));
                          // Prelims / Mains folders (if any test has a category), then
                          // subject folders, then tests without a subject.
                          final byStage = splitMockTestsByStage(tests);
                          if (!byStage.hasStages) return Column(children: _mockSubjectTiles(tests, 28));
                          return Column(
                            children: [
                              for (final stage in [kStagePrelims, kStageMains])
                                if ((stage == kStagePrelims ? byStage.prelims : byStage.mains).isNotEmpty)
                                  ExpansionTile(
                                    iconColor: AppC.accent,
                                    collapsedIconColor: AppC.muted,
                                    tilePadding: const EdgeInsets.only(left: 28, right: 16),
                                    leading: Text(mockStageEmoji(stage), style: const TextStyle(fontSize: 18)),
                                    title: Text(mockStageLabel(stage), style: TextStyle(color: AppC.text, fontSize: 14)),
                                    subtitle: Text(
                                      '${(stage == kStagePrelims ? byStage.prelims : byStage.mains).length} tests',
                                      style: TextStyle(color: AppC.muted, fontSize: 11),
                                    ),
                                    children: _mockSubjectTiles(stage == kStagePrelims ? byStage.prelims : byStage.mains, 44),
                                  ),
                              ..._mockSubjectTiles(byStage.none, 28),
                            ],
                          );
                        },
                      ),
                    ],
                  ))
              .toList(),
        );
      },
    );
  }
}
