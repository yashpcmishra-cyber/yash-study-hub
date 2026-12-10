import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app_colors.dart';
import '../../app_globals.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../utils/open_link.dart';
import '../home_screen.dart';
import '../profile/profile_screen.dart';
import 'signup_screen.dart';

/// The very first screen a student sees if they are not logged in yet.
/// Splash screen decides whether to show this (see splash_screen.dart).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _auth = AuthService();
  final _fs = FirestoreService();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final AnimationController _logoCtrl;
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _logoCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4600),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_logoCtrl.isAnimating) _logoCtrl.repeat();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _logoCtrl.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _logoCtrl.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final email = _email.text.trim();
    final pass = _password.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Please enter both email and password. / ईमेल और पासवर्ड दोनों डालें।');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await _auth.login(email, pass);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _loading = false;
        _error = err;
      });
      return;
    }
    try {
      final uid = _auth.currentUser!.uid;
      final profile = await _fs.getStudentProfile(uid);
      if (!mounted) return;
      if (profile == null || !profile.profileComplete) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const ProfileScreen(isSetup: true)));
      } else {
        await syncLocalStudentIdentity(email, profile.name);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
      }
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    }
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email above first, then tap "Forgot password?". / पहले ऊपर ईमेल डालें।');
      return;
    }
    final err = await _auth.resetPassword(email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ?? 'Password reset link sent to $email / रीसेट लिंक भेज दिया गया है।'),
    ));
  }

  Widget _featureCard(String icon, String title, String sub) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppC.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppC.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(icon, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: AppC.text, fontSize: 12, fontWeight: FontWeight.w700, height: 1.2)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(color: AppC.muted, fontSize: 10.5, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _socialPill(String label, String url) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => openExternalLink(context, url),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: AppC.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppC.divider),
        ),
        child: Text(
          label,
          style: TextStyle(color: AppC.text, fontSize: 11.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _build3dLogo() {
    return AnimatedBuilder(
      animation: _logoCtrl,
      builder: (context, child) {
        final wave = math.sin(_logoCtrl.value * 2 * math.pi);
        final dy = -3.0 * (wave + 1.0);
        final rx = (wave * 0.09);
        final ry = (-wave * 0.13);
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..translate(0.0, dy)
          ..rotateX(rx)
          ..rotateY(ry);
        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: child,
        );
      },
      child: Container(
        width: 88,
        height: 88,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF8D6), Color(0xFFFFD400), Color(0xFFB45309)],
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.42), blurRadius: 24, offset: const Offset(0, 14)),
            const BoxShadow(color: Color(0xFF78350F), blurRadius: 0, offset: Offset(0, 5)),
          ],
        ),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: Container(
                width: double.infinity,
                height: double.infinity,
                color: Colors.white,
                child: Image.asset(
                  'assets/logo.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Center(child: Text('🎓', style: TextStyle(fontSize: 38))),
                ),
              ),
            ),
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(19),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.45),
                      Colors.white.withValues(alpha: 0.05),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.44, 0.56],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const cfg = AppConfigModel();
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF04094F), Color(0xFF0B1D8A), Color(0xFF1E40AF)],
                  ),
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                ),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => AppTheme.toggle(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                          ),
                          child: Text(
                            AppTheme.effectiveLight ? '🌙 Dark' : '☀️ Light',
                            style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _build3dLogo(),
                    const SizedBox(height: 14),
                    const Text(
                      'Yash Study Hub',
                      style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Bank · SSC · Railway · State Exams',
                      style: TextStyle(color: Color(0xFFFFD400), fontSize: 12.5, fontWeight: FontWeight.w700),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Mock Tests, Free MCQs, PDF Library, Video Classes & Daily Quiz\nमॉक टेस्ट, फ्री MCQ, PDF लाइब्रेरी, वीडियो क्लास और डेली क्विज़',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 11.5, height: 1.4),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -16),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppC.bg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppC.divider),
                    boxShadow: [
                      BoxShadow(color: const Color(0xFF060D66).withValues(alpha: 0.12), blurRadius: 24, offset: const Offset(0, 10)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppC.card,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 9),
                                decoration: BoxDecoration(
                                  color: AppC.accent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  'Login / लॉगिन',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppTheme.effectiveLight ? Colors.white : AppC.onGold,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(9),
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignUpScreen())),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 9),
                                  child: Text(
                                    'Create Profile',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: AppC.muted, fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        style: TextStyle(color: AppC.text),
                        decoration: InputDecoration(
                          labelText: 'Email / ईमेल',
                          labelStyle: TextStyle(color: AppC.muted),
                          prefixIcon: Icon(Icons.email_outlined, color: AppC.muted),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _password,
                        obscureText: _obscure,
                        style: TextStyle(color: AppC.text),
                        decoration: InputDecoration(
                          labelText: 'Password / पासवर्ड',
                          labelStyle: TextStyle(color: AppC.muted),
                          prefixIcon: Icon(Icons.lock_outline, color: AppC.muted),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, color: AppC.muted),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _forgotPassword,
                          child: Text('Forgot password?', style: TextStyle(color: AppC.accent, fontSize: 12.5)),
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(_error!, style: TextStyle(color: AppC.orange, fontSize: 12.5), textAlign: TextAlign.center),
                        ),
                      ElevatedButton(
                        onPressed: _loading ? null : _login,
                        child: _loading
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Login / लॉगिन करें'),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('New here? ', style: TextStyle(color: AppC.muted, fontSize: 13)),
                          GestureDetector(
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignUpScreen())),
                            child: Text('Create Profile', style: TextStyle(color: AppC.accent, fontSize: 13, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('✨ What you get / ऐप में क्या मिलेगा', style: TextStyle(color: AppC.accent, fontSize: 13.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _featureCard('📝', 'Mock Tests & Free MCQs', 'मॉक टेस्ट और फ्री MCQ')),
                        const SizedBox(width: 8),
                        Expanded(child: _featureCard('📚', 'PDF Library & Batches', 'PDF लाइब्रेरी और पेड बैच')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _featureCard('🎥', 'Video Classes', 'वीडियो क्लास')),
                        const SizedBox(width: 8),
                        Expanded(child: _featureCard('📰', 'Daily CA & Quiz', 'दैनिक करेंट अफेयर्स और क्विज़')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _featureCard('🔁', 'Smart Revision', 'मिस्टेक बुक और फ़ॉर्मूला शीट')),
                        const SizedBox(width: 8),
                        Expanded(child: _featureCard('🔥', 'Streak & Badges', 'स्ट्रीक, बैज और प्रोग्रेस सिंक')),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _socialPill('✈️ Telegram', cfg.telegramUrl),
                          _socialPill('💬 WhatsApp', cfg.whatsappUrl),
                          _socialPill('▶️ YouTube', cfg.youtubeUrl),
                          _socialPill('📸 Instagram', kInstagramUrl),
                          _socialPill('📘 Facebook', kFacebookUrl),
                          _socialPill('✉️ Mail', 'mailto:${cfg.paymentEmail}'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: Text('© Yash Study Hub · Official Android App', style: TextStyle(color: AppC.muted, fontSize: 11)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
