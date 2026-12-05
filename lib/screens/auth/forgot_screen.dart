import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import 'auth_header.dart';

class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});

  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await context.read<AuthController>().sendReset(_email.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
      _sent = err == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.cream,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.canPop() ? context.pop() : context.go('/login'),
              icon: Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: K.ink),
              label: Text(context.tr('backToLogin'), style: TextStyle(color: K.ink, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 24),
          if (_sent)
            KCard(
              padding: const EdgeInsets.all(22),
              child: Column(children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(color: K.greenSoft, shape: BoxShape.circle),
                  child: Icon(Icons.check, color: K.green, size: 30),
                ),
                const SizedBox(height: 14),
                Text(context.tr('checkEmail'), style: T.h1.copyWith(fontSize: 24)),
                const SizedBox(height: 6),
                Text(
                  context.tr('resetSentBody').replaceAll('{email}', _email.text.trim()),
                  textAlign: TextAlign.center,
                  style: T.body,
                ),
                const SizedBox(height: 18),
                KButton(label: context.tr('returnToLogin'), onPressed: () => context.go('/login')),
                TextButton(
                  onPressed: _busy ? null : _send,
                  child: Text(context.tr('resendLink'), style: TextStyle(color: K.crimson, fontWeight: FontWeight.w700)),
                ),
              ]),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: K.crimsonSoft, borderRadius: BorderRadius.circular(20)),
                    child: Icon(Icons.lock_reset, color: K.crimson, size: 30),
                  ),
                  const SizedBox(height: 16),
                  Text(context.tr('resetPassword'), style: T.h1),
                  const SizedBox(height: 4),
                  Text(context.tr('resetSub'), style: T.body.copyWith(color: K.muted)),
                  const SizedBox(height: 22),
                  KField(
                    label: context.tr('email'),
                    controller: _email,
                    hint: 'you@example.com',
                    icon: Icons.mail_outline,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    validator: validateEmail,
                    onSubmitted: (_) => _send(),
                  ),
                  if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
                  const SizedBox(height: 18),
                  KButton(label: context.tr('sendResetLink'), loading: _busy, onPressed: _send),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
