import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_provider.dart';
import 'login_screen.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameCtl = TextEditingController();
  final _emailCtl = TextEditingController();
  final _passCtl = TextEditingController();
  final _confirmCtl = TextEditingController();
  bool _obscurePass = true;
  bool _obscureConfirm = true;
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
    _nameCtl.dispose();
    _emailCtl.dispose();
    _passCtl.dispose();
    _confirmCtl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      final user = await ref.read(authRepositoryProvider).register(
        email: _emailCtl.text.trim(),
        password: _passCtl.text,
        displayName: _nameCtl.text.trim(),
      );
      await ref.read(syncServiceProvider).pushLocalDataToCloud(user.id);
      // AuthGate will automatically navigate to home. Pop back to root
      // so the updated auth state becomes visible (shows ZenithHome).
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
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
        _nebulaGlow(top: -100, left: -80, color: const Color(0xFF6C63FF)),
        _nebulaGlow(bottom: -100, right: -60, color: const Color(0xFF78DFFF)),
        SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(height: 30),
                    _logo(),
                    const SizedBox(height: 14),
                    const Text('Zenith', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w300, fontStyle: FontStyle.italic, letterSpacing: 4)),
                    const SizedBox(height: 6),
                    Text('JOIN THE STARGAZERS', style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 11, letterSpacing: 4, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 36),
                    _formCard(),
                    const SizedBox(height: 24),
                    _loginLink(),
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
        boxShadow: [BoxShadow(color: const Color(0xFF6C63FF).withValues(alpha: 0.25), blurRadius: 32, spreadRadius: 4)]),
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
        Text('CREATE ACCOUNT', style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 11, letterSpacing: 3, fontWeight: FontWeight.w600)),
        const SizedBox(height: 20),
        if (_error != null) ...[_errorBanner(_error!), const SizedBox(height: 16)],
        zenithTextField(controller: _nameCtl, hint: 'Display name', icon: Icons.person_outline,
          validator: (v) { if (v == null || v.trim().isEmpty) return 'Name is required'; return null; }),
        const SizedBox(height: 14),
        zenithTextField(controller: _emailCtl, hint: 'Email address', icon: Icons.mail_outline, keyboardType: TextInputType.emailAddress,
          validator: (v) { if (v == null || v.trim().isEmpty) return 'Email is required'; if (!v.contains('@')) return 'Enter a valid email'; return null; }),
        const SizedBox(height: 14),
        zenithTextField(controller: _passCtl, hint: 'Password', icon: Icons.lock_outline, obscure: _obscurePass,
          suffixIcon: IconButton(icon: Icon(_obscurePass ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.white.withValues(alpha: 0.3), size: 20), onPressed: () => setState(() => _obscurePass = !_obscurePass)),
          validator: (v) { if (v == null || v.isEmpty) return 'Password is required'; if (v.length < 6) return 'At least 6 characters'; return null; }),
        const SizedBox(height: 14),
        zenithTextField(controller: _confirmCtl, hint: 'Confirm password', icon: Icons.lock_outline, obscure: _obscureConfirm,
          suffixIcon: IconButton(icon: Icon(_obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.white.withValues(alpha: 0.3), size: 20), onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm)),
          validator: (v) { if (v != _passCtl.text) return 'Passwords do not match'; return null; }),
        const SizedBox(height: 24),
        zenithPrimaryButton(label: 'Create Account', onPressed: _loading ? null : _register, isLoading: _loading),
      ])),
    );
  }

  Widget _loginLink() {
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text('Already have an account? ', style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 14)),
      GestureDetector(
        onTap: () => Navigator.of(context).pushReplacement(PageRouteBuilder(
          pageBuilder: (_, _, _) => const LoginScreen(),
          transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim,
            child: SlideTransition(position: Tween(begin: const Offset(-0.05, 0), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)), child: child)),
          transitionDuration: const Duration(milliseconds: 350))),
        child: const Text('Sign In', style: TextStyle(color: Color(0xFF78DFFF), fontSize: 14, fontWeight: FontWeight.w600))),
    ]);
  }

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
}
