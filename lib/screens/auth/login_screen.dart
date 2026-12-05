import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/router.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import 'auth_header.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.initialRole = Role.buyer});
  final Role initialRole;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late Role _role = widget.initialRole;
  bool _busy = false;
  bool _googleBusy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _goHome() async {
    final auth = context.read<AuthController>();
    for (var i = 0; i < 50 && auth.profile == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted) return;
    context.go(homeRouteFor(auth, context.read<AppState>()));
  }

  Future<void> _login() async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) {
      setState(() => _error = context.trNow('loginFix'));
      return;
    }
    setState(() => _busy = true);
    final err = await context.read<AuthController>().signIn(
          email: _email.text,
          password: _password.text,
          asRole: _role,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      setState(() => _error = err);
    } else {
      await _goHome();
    }
  }

  Future<void> _google() async {
    setState(() {
      _error = null;
      _googleBusy = true;
    });
    final err = await context.read<AuthController>().signInWithGoogle(lang: context.read<AppState>().lang);
    if (!mounted) return;
    setState(() => _googleBusy = false);
    if (err != null) {
      setState(() => _error = err);
    } else {
      await _goHome();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBuyer = _role == Role.buyer;
    return Scaffold(
      backgroundColor: K.cream,
      body: SingleChildScrollView(
        child: Column(children: [
          AuthHeader(
            title: context.tr('welcomeBack'),
            subtitle: context.tr('welcomeBackSub'),
            onBack: () => context.canPop() ? context.pop() : context.go('/onboarding'),
          ),
          Form(
            key: _form,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  RoleSwitch(
                    label: context.tr('logInAs'),
                    value: _role,
                    onChanged: (r) => setState(() {
                      _role = r;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 14),
                  KField(
                    label: isBuyer ? context.tr('email') : context.tr('businessEmail'),
                    controller: _email,
                    hint: 'you@example.com',
                    icon: Icons.mail_outline,
                    keyboardType: TextInputType.emailAddress,
                    validator: validateEmail,
                    autofillHints: const [AutofillHints.email],
                  ),
                  const SizedBox(height: 12),
                  KField(
                    label: context.tr('password'),
                    controller: _password,
                    hint: context.tr('passwordHint'),
                    icon: Icons.lock_outline,
                    password: true,
                    validator: validatePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _login(),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => context.push('/forgot'),
                      child: Text(context.tr('forgotPassword'),
                          style: TextStyle(
                              color: K.crimson, fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
                    ),
                  ),
                  if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 12)],
                  KButton(
                    label: _busy ? context.tr('loggingIn') : context.tr('logIn'),
                    loading: _busy,
                    style: isBuyer ? KButtonStyle.primary : KButtonStyle.dark,
                    onPressed: _login,
                  ),
                  if (isBuyer) ...[
                    const SizedBox(height: 14),
                    const OrDivider(),
                    const SizedBox(height: 14),
                    KButton(
                      label: _googleBusy ? context.tr('connectingGoogle') : context.tr('continueGoogle'),
                      style: KButtonStyle.outline,
                      height: 52,
                      loading: _googleBusy,
                      leading: const GoogleBadge(),
                      onPressed: _google,
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    Text(context.tr('supplierLoginNote'), style: T.small, textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 20),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(isBuyer ? context.tr('newToKhoj') : context.tr('newSupplier'),
                        style: TextStyle(color: K.muted, fontSize: 15)),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => context.push(isBuyer ? '/signup' : '/supplier-signup'),
                      child: Text(isBuyer ? context.tr('createAccount') : context.tr('createSupplierAccount'),
                          style: TextStyle(
                              color: K.crimson,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              decoration: TextDecoration.underline)),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
