import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_provider.dart';
import '../widgets/zenith_snackbar.dart';
import 'register_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailCtl = TextEditingController();
  final _passCtl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;
  late final AnimationController _starCtl;

  @override
  void initState() {
    super.initState();
    _starCtl = AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();
  }

  @override
  void dispose() {
    _starCtl.dispose();
    _emailCtl.dispose();
    _passCtl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      final user = await ref.read(authRepositoryProvider).signIn(
        email: _emailCtl.text.trim(),
        password: _passCtl.text,
      );
      await ref.read(syncServiceProvider).pullCloudDataToLocal(user.id);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailCtl.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email first, then tap Forgot Password.');
      return;
    }
    try {
      await ref.read(authRepositoryProvider).sendPasswordResetEmail(email);
      if (!mounted) return;
      showZenithSnackBar(context, 'Password reset link sent to $email', type: SnackBarType.success);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060B15),
      body: Stack(children: [
        AnimatedBuilder(
          animation: _starCtl,
          builder: (ctx, _) => CustomPaint(
            size: MediaQuery.of(ctx).size,
            painter: StarFieldPainter(_starCtl.value),
          ),
        ),
        _nebulaGlow(top: -80, right: -80, color: const Color(0xFF78DFFF)),
        _nebulaGlow(bottom: -120, left: -60, color: const Color(0xFF6C63FF)),
        SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(height: 40),
                    _logo(),
                    const SizedBox(height: 14),
                    const Text('Zenith', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w300, fontStyle: FontStyle.italic, letterSpacing: 4)),
                    const SizedBox(height: 6),
                    Text('EXPLORE THE COSMOS', style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 11, letterSpacing: 4, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 44),
                    _formCard(),
                    const SizedBox(height: 24),
                    _registerLink(),
                    const SizedBox(height: 40),
                  ]),
                ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                  splashRadius: 24,
                ),
              ),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _nebulaGlow({double? top, double? bottom, double? left, double? right, required Color color}) {
    return Positioned(top: top, bottom: bottom, left: left, right: right,
      child: Container(width: 320, height: 320, decoration: BoxDecoration(shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color.withValues(alpha: 0.07), Colors.transparent]))));
  }

  Widget _logo() {
    return Container(width: 90, height: 90,
      decoration: BoxDecoration(shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: const Color(0xFF78DFFF).withValues(alpha: 0.25), blurRadius: 32, spreadRadius: 4)]),
      child: ClipOval(child: Image.asset('assets/icon/app_icon.png', fit: BoxFit.cover)));
  }

  Widget _formCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04), borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 30, offset: const Offset(0, 10))]),
      child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('SIGN IN', style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 11, letterSpacing: 3, fontWeight: FontWeight.w600)),
        const SizedBox(height: 20),
        if (_error != null) ...[_errorBanner(_error!), const SizedBox(height: 16)],
        zenithTextField(controller: _emailCtl, hint: 'Email address', icon: Icons.mail_outline, keyboardType: TextInputType.emailAddress,
          validator: (v) { if (v == null || v.trim().isEmpty) return 'Email is required'; if (!v.contains('@')) return 'Enter a valid email'; return null; }),
        const SizedBox(height: 14),
        zenithTextField(controller: _passCtl, hint: 'Password', icon: Icons.lock_outline, obscure: _obscure,
          suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.white.withValues(alpha: 0.3), size: 20), onPressed: () => setState(() => _obscure = !_obscure)),
          validator: (v) { if (v == null || v.isEmpty) return 'Password is required'; return null; }),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _forgotPassword, style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2)),
          child: Text('Forgot password?', style: TextStyle(color: const Color(0xFF78DFFF).withValues(alpha: 0.7), fontSize: 12)))),
        const SizedBox(height: 18),
        zenithPrimaryButton(label: 'Sign In', onPressed: _loading ? null : _login, isLoading: _loading),
      ])),
    );
  }

  Widget _registerLink() {
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text("Don't have an account? ", style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 14)),
      GestureDetector(
        onTap: () => Navigator.of(context).pushReplacement(PageRouteBuilder(
          pageBuilder: (_, _, _) => const RegisterScreen(),
          transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim,
            child: SlideTransition(position: Tween(begin: const Offset(0.05, 0), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)), child: child)),
          transitionDuration: const Duration(milliseconds: 350))),
        child: const Text('Sign Up', style: TextStyle(color: Color(0xFF78DFFF), fontSize: 14, fontWeight: FontWeight.w600))),
    ]);
  }
}

// ── Shared widgets ──────────────────────────────────────────────────

Widget _errorBanner(String msg) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFFFF6B6B).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFFF6B6B).withValues(alpha: 0.2))),
    child: Row(children: [
      Icon(Icons.error_outline, color: const Color(0xFFFF6B6B).withValues(alpha: 0.8), size: 18),
      const SizedBox(width: 10),
      Expanded(child: Text(msg, style: TextStyle(color: const Color(0xFFFF6B6B).withValues(alpha: 0.9), fontSize: 13))),
    ]));
}

Widget zenithTextField({
  required TextEditingController controller, required String hint, required IconData icon,
  TextInputType? keyboardType, bool obscure = false, Widget? suffixIcon, String? Function(String?)? validator,
}) {
  return TextFormField(
    controller: controller, keyboardType: keyboardType, obscureText: obscure, validator: validator,
    cursorColor: Colors.white,
    style: const TextStyle(color: Colors.white, fontSize: 15),
    decoration: InputDecoration(
      hintText: hint, hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.25)),
      prefixIcon: Icon(icon, color: Colors.white.withValues(alpha: 0.25), size: 20), suffixIcon: suffixIcon,
      filled: true, fillColor: Colors.white.withValues(alpha: 0.04),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF78DFFF), width: 1.2)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFF6B6B), width: 1)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFF6B6B), width: 1.2)),
      errorStyle: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 11)));
}

Widget zenithPrimaryButton({required String label, required VoidCallback? onPressed, bool isLoading = false}) {
  return AnimatedContainer(duration: const Duration(milliseconds: 200), height: 54,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
      gradient: const LinearGradient(colors: [Color(0xFF78DFFF), Color(0xFF5BC4F0)]),
      boxShadow: [BoxShadow(color: const Color(0xFF78DFFF).withValues(alpha: isLoading ? 0.0 : 0.25), blurRadius: 20, offset: const Offset(0, 6))]),
    child: ElevatedButton(onPressed: onPressed,
      style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), padding: EdgeInsets.zero),
      child: isLoading
        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF060B15)))
        : Text(label, style: const TextStyle(color: Color(0xFF060B15), fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.5))));
}

// ── Star field painter ──────────────────────────────────────────────

class StarFieldPainter extends CustomPainter {
  StarFieldPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(42);
    final paint = Paint();
    for (int i = 0; i < 120; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final baseR = rng.nextDouble() * 1.5 + 0.3;
      final phase = rng.nextDouble() * 2 * pi;
      final speed = rng.nextDouble() * 3 + 1;
      final tw = (sin(progress * 2 * pi * speed + phase) + 1) / 2;
      final opacity = 0.15 + tw * 0.6;
      final r = baseR * (0.6 + tw * 0.4);
      paint.color = Color.lerp(Colors.white.withValues(alpha: opacity), const Color(0xFF78DFFF).withValues(alpha: opacity), rng.nextDouble() * 0.3)!;
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(StarFieldPainter old) => true;
}
