import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../auth/auth_header.dart' show ErrorBanner;
import 'admin_shell.dart' show KA;

/// Admin portal log-in (web). Only accounts with role "admin" get in.
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    // "Remember me" off = signed out when the browser tab closes.
    if (kIsWeb) {
      try {
        await FirebaseAuth.instance.setPersistence(_remember ? Persistence.LOCAL : Persistence.SESSION);
      } catch (_) {}
    }
    if (!mounted) return;
    final err = await context.read<AuthController>().signInAdmin(email: _email.text, password: _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err == null) context.go('/admin');
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final form = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Form(
          key: _form,
          child: AutofillGroup(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(28), children: [
              if (!wide) ...[
                Row(children: [KhojLogo(size: 44), SizedBox(width: 10), Text('Khoj Admin', style: T.h2)]),
                const SizedBox(height: 24),
              ],
              Text('Admin portal', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: K.ink)),
              const SizedBox(height: 4),
              Text('Enter your credentials to access operations.', style: TextStyle(fontSize: 15, color: K.muted)),
              const SizedBox(height: 22),
              KField(
                label: 'Email',
                controller: _email,
                hint: 'admin@khoj.com.np',
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: validateEmail,
              ),
              const SizedBox(height: 14),
              KField(
                label: 'Password',
                controller: _password,
                hint: 'Enter your password',
                icon: Icons.lock_outline,
                password: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                validator: (v) => (v ?? '').isEmpty ? 'Enter your password.' : null,
                onSubmitted: (_) => _login(),
              ),
              const SizedBox(height: 6),
              Row(children: [
                SizedBox(
                  width: 28,
                  child: Checkbox(
                    value: _remember,
                    activeColor: K.crimson,
                    onChanged: (v) => setState(() => _remember = v ?? true),
                  ),
                ),
                const SizedBox(width: 4),
                Text('Remember me', style: TextStyle(fontSize: 14, color: K.body)),
                const Spacer(),
                InkWell(
                  onTap: () => context.push('/forgot'),
                  child: Text('Forgot password?',
                      style: TextStyle(
                        color: K.crimson,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor: K.crimson,
                      )),
                ),
              ]),
              const SizedBox(height: 14),
              if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 12)],
              KButton(label: _busy ? 'Logging in…' : 'Log in to dashboard', loading: _busy, onPressed: _login),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: K.greenSoft, borderRadius: K.r12),
                child: Row(children: [
                  Icon(Icons.verified_user_outlined, color: K.green, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Administrator accounts only. Buyers and suppliers use the Khoj mobile app.',
                        style: TextStyle(color: K.green, fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: K.surface,
      body: wide ? Row(children: [const Expanded(child: _BrandPanel()), Expanded(child: form)]) : SafeArea(child: form),
    );
  }
}

/// Crimson left half with brand, headline and the two decorative circles.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) => ClipRect(
        child: Container(
          color: K.crimson,
          child: Stack(children: [
            Positioned(right: -170, bottom: -220, child: _ring(420)),
            Positioned(right: -110, bottom: -160, child: _ring(300)),
            Padding(
              padding: const EdgeInsets.all(48),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: const Color(0xFFF5F3E8), borderRadius: BorderRadius.circular(14)),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 12),
                  const Text.rich(TextSpan(
                    style: TextStyle(color: K.white, fontSize: 24, fontWeight: FontWeight.w800),
                    children: [TextSpan(text: 'Khoj '), TextSpan(text: 'Admin', style: TextStyle(color: KA.gold))],
                  )),
                ]),
                const Spacer(),
                const Text('KHOJ OPERATIONS',
                    style: TextStyle(color: KA.gold, fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 14)),
                const SizedBox(height: 10),
                const Text('Build trust.\nEnable\ndiscovery.',
                    style: TextStyle(color: K.white, fontSize: 56, height: 1.05, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                const SizedBox(
                  width: 460,
                  child: Text(
                    'Manage the marketplace that connects Nepal’s buyers with verified material suppliers.',
                    style: TextStyle(color: Color(0xFFF6D9DD), fontSize: 18, height: 1.45),
                  ),
                ),
                const Spacer(),
                const Text('Secure administrator access', style: TextStyle(color: Color(0xFFF6D9DD), fontSize: 14)),
              ]),
            ),
          ]),
        ),
      );

  static Widget _ring(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFBC3048))),
      );
}
