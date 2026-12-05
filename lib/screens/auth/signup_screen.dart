import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import 'auth_header.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _buyerType = 'Individual';
  bool _agree = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    final ok = _form.currentState?.validate() ?? false;
    if (!ok) return;
    if (!_agree) {
      setState(() => _error = context.trNow('agreeTermsError'));
      return;
    }
    setState(() => _busy = true);
    final err = await context.read<AuthController>().signUpBuyer(
          name: _name.text,
          email: _email.text,
          phone: _phone.text.replaceAll(RegExp(r'\D'), ''),
          password: _password.text,
          buyerType: _buyerType,
          lang: context.read<AppState>().lang,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    context.toast(context.trNow('accountCreated'));
    context.go('/location');
  }

  @override
  Widget build(BuildContext context) {
    Widget typeChip(String value, String label) {
      final on = _buyerType == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _buyerType = value),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? K.selectSoft : K.surface,
              borderRadius: K.r12,
              border: Border.all(color: on ? K.crimson : K.line2, width: 1.5),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 14, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? K.crimsonDark : K.ink)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: K.cream,
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Align(alignment: Alignment.centerLeft, child: KBackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/login'))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.tr('createYourAccount'), style: T.h1),
                Text(context.tr('createSub'), style: T.small.copyWith(fontSize: 14)),
                const SizedBox(height: 14),
                RoleSwitch(
                  label: context.tr('createAccountAs'),
                  value: Role.buyer,
                  onChanged: (r) {
                    if (r == Role.supplier) context.go('/supplier-signup');
                  },
                ),
                const SizedBox(height: 14),
                KField(
                  label: context.tr('fullName'),
                  controller: _name,
                  hint: context.tr('fullNameHint'),
                  icon: Icons.person_outline,
                  autofillHints: const [AutofillHints.name],
                  validator: (v) => (v ?? '').trim().length < 2 ? context.trNow('nameError') : null,
                ),
                const SizedBox(height: 12),
                KField(
                  label: context.tr('email'),
                  controller: _email,
                  hint: 'you@example.com',
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: validateEmail,
                ),
                const SizedBox(height: 12),
                KField(
                  label: context.tr('mobile'),
                  controller: _phone,
                  hint: '98XXXXXXXX',
                  icon: Icons.phone_outlined,
                  prefixText: '+977 ',
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  validator: validateNepalPhone,
                ),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: KField(
                      label: context.tr('password'),
                      controller: _password,
                      hint: context.tr('min8'),
                      password: true,
                      validator: validateNewPassword,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KField(
                      label: context.tr('confirm'),
                      controller: _confirm,
                      hint: context.tr('reEnter'),
                      password: true,
                      textInputAction: TextInputAction.done,
                      validator: (v) => v != _password.text ? context.trNow('passwordsDontMatch') : null,
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                Text(context.tr('buyingAs'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Row(children: [
                  typeChip('Individual', context.tr('individual')),
                  const SizedBox(width: 8),
                  typeChip('Contractor', context.tr('contractor')),
                  const SizedBox(width: 8),
                  typeChip('Business', context.tr('business')),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Checkbox(
                    value: _agree,
                    activeColor: K.crimson,
                    onChanged: (v) => setState(() => _agree = v ?? false),
                  ),
                  Expanded(child: Text(context.tr('agreeTerms'), style: T.small)),
                ]),
                if (_error != null) ...[const SizedBox(height: 6), ErrorBanner(_error!)],
                const SizedBox(height: 14),
                KButton(
                  label: _busy ? context.tr('creatingAccount') : context.tr('createAccount'),
                  loading: _busy,
                  onPressed: _submit,
                ),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(context.tr('haveAccount'), style: TextStyle(color: K.muted, fontSize: 15)),
                  const SizedBox(width: 4),
                  GestureDetector(
                    onTap: () => context.go('/login'),
                    child: Text(context.tr('logIn'),
                        style: TextStyle(
                            color: K.crimson, fontWeight: FontWeight.w700, fontSize: 15, decoration: TextDecoration.underline)),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
