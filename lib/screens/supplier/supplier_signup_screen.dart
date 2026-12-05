import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/tx.dart';
import '../../core/app_state.dart';
import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../auth/auth_header.dart';
import 'documents.dart';
import '../../services/account_db.dart';

/// Supplier sign-up in two steps:
///   1. Business details + login
///   2. Location, PAN / VAT and main categories -> "Submit for verification"
class SupplierSignupScreen extends StatefulWidget {
  const SupplierSignupScreen({super.key});

  @override
  State<SupplierSignupScreen> createState() => _SupplierSignupScreenState();
}

class _SupplierSignupScreenState extends State<SupplierSignupScreen> {
  final _form1 = GlobalKey<FormState>();
  final _form2 = GlobalKey<FormState>();

  // step 1
  final _business = TextEditingController();
  final _contact = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _type = 'Wholesaler';

  // step 2
  final _address = TextEditingController();
  final _panVat = TextEditingController();
  final _regNo = TextEditingController();
  Place? _city;
  final Set<String> _cats = {};
  final Map<String, Uint8List> _docs = {};
  bool _agree = false;

  int _step = 1;
  bool _busy = false;
  String? _error;

  static const _categories = [
    ('construction', 'Construction'),
    ('electronics', 'Electronics'),
    ('plastics', 'Plastics'),
    ('textiles', 'Textiles'),
    ('machinery', 'Machinery'),
    ('chemicals', 'Chemicals'),
    ('agriculture', 'Agriculture'),
    ('packaging', 'Packaging'),
  ];

  @override
  void dispose() {
    for (final c in [_business, _contact, _email, _phone, _password, _confirm, _address, _panVat, _regNo]) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    setState(() => _error = null);
    if (!(_form1.currentState?.validate() ?? false)) return;
    setState(() => _step = 2);
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!(_form2.currentState?.validate() ?? false)) return;
    final rules = await AccountDb.instance.settings().first.catchError((Object _) => const AppSettings());
    if (!mounted) return;
    final problem = !rules.allowSupplierSignup
        ? tx('New supplier sign-ups are paused by Khoj right now. Please try again later or contact support.')
        : _city == null
            ? tx('Choose the city where your shop or warehouse is.')
            : _cats.isEmpty
                ? tx('Choose at least one category you sell in.')
                : rules.requireDocuments && _docs['registration'] == null
                    ? tx('Add a photo of your registration certificate.')
                    : rules.requireDocuments && _docs['panVat'] == null
                        ? tx('Add a photo of your PAN / VAT certificate.')
                        : !_agree
                            ? tx('Please agree to the Supplier terms and Privacy Policy.')
                            : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() => _busy = true);
    final err = await context.read<AuthController>().signUpSupplier(
          businessName: _business.text,
          contactPerson: _contact.text,
          email: _email.text,
          businessPhone: _phone.text.replaceAll(RegExp(r'[^\d-]'), ''),
          password: _password.text,
          businessType: _type,
          address: _address.text,
          city: _city!.name.split(',').last.trim(),
          lat: _city!.point.lat,
          lng: _city!.point.lng,
          panVat: _panVat.text,
          regNo: _regNo.text,
          categories: _cats.toList(),
          documents: Map.of(_docs),
          lang: context.read<AppState>().lang,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      // An email problem belongs to step 1 — send them back there.
      final emailProblem = err.contains('email') || err.contains('password');
      setState(() {
        _error = err;
        if (emailProblem) _step = 1;
      });
      return;
    }
    context.go('/sp/verification');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step == 2) setState(() => _step = 1);
      },
      child: Scaffold(
        backgroundColor: K.cream,
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Align(
              alignment: Alignment.centerLeft,
              child: KBackButton(onPressed: () {
                if (_step == 2) {
                  setState(() => _step = 1);
                } else if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/login?role=supplier');
                }
              }),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _step == 1 ? _stepOne(context) : _stepTwo(context),
            ),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- step 1
  Widget _stepOne(BuildContext context) {
    Widget typeChip(String value) {
      final on = _type == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _type = value),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? K.selectSoft : K.surface,
              borderRadius: K.r12,
              border: Border.all(color: on ? K.crimson : K.line2, width: 1.5),
            ),
            child: Text(tx(value),
                style: TextStyle(
                    fontSize: 13.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? K.crimsonDark : K.ink)),
          ),
        ),
      );
    }

    return Form(
      key: _form1,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _StepTag(tx('SUPPLIER · STEP 1 OF 2')),
        const SizedBox(height: 6),
        Text(tx('Create supplier account'), style: T.h1),
        Text(tx('Business details · व्यापार खाता'), style: T.small.copyWith(fontSize: 14)),
        const SizedBox(height: 14),
        RoleSwitch(
          label: context.tr('createAccountAs'),
          value: Role.supplier,
          onChanged: (r) {
            if (r == Role.buyer) context.go('/signup');
          },
        ),
        const SizedBox(height: 14),
        KField(
          label: tx('Business name'),
          controller: _business,
          hint: tx('e.g. Everest Hardware'),
          icon: Icons.storefront_outlined,
          autofillHints: const [AutofillHints.organizationName],
          validator: (v) => (v ?? '').trim().length < 3 ? tx('Enter your business name.') : null,
        ),
        const SizedBox(height: 12),
        KField(
          label: tx('Owner / contact person'),
          controller: _contact,
          hint: tx('Full name'),
          icon: Icons.person_outline,
          autofillHints: const [AutofillHints.name],
          validator: (v) => (v ?? '').trim().length < 2 ? tx('Enter the contact person’s name.') : null,
        ),
        const SizedBox(height: 12),
        KField(
          label: tx('Business email'),
          controller: _email,
          hint: 'you@business.com.np',
          icon: Icons.mail_outline,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          validator: validateEmail,
        ),
        const SizedBox(height: 12),
        KField(
          label: tx('Business phone'),
          controller: _phone,
          hint: '98XXXXXXXX or 01-XXXXXXX',
          icon: Icons.phone_outlined,
          prefixText: '+977 ',
          keyboardType: TextInputType.phone,
          validator: _validateBusinessPhone,
        ),
        const SizedBox(height: 4),
        Text(tx('Buyers can call this number from your profile.'), style: T.tiny),
        const SizedBox(height: 14),
        Text(tx('Business type'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(children: [
          typeChip('Manufacturer'),
          const SizedBox(width: 8),
          typeChip('Wholesaler'),
          const SizedBox(width: 8),
          typeChip('Retailer'),
        ]),
        const SizedBox(height: 14),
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
        if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
        const SizedBox(height: 18),
        KButton(label: tx('Continue'), icon: Icons.arrow_forward, onPressed: _next),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(tx('Already selling on Khoj?'), style: TextStyle(color: K.muted, fontSize: 15)),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => context.go('/login?role=supplier'),
            child: Text(context.tr('logIn'),
                style: TextStyle(
                    color: K.crimson, fontWeight: FontWeight.w700, fontSize: 15, decoration: TextDecoration.underline)),
          ),
        ]),
      ]),
    );
  }

  // ---------------------------------------------------------------- step 2
  Widget _stepTwo(BuildContext context) {
    return Form(
      key: _form2,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _StepTag(tx('SUPPLIER · STEP 2 OF 2')),
        const SizedBox(height: 6),
        Text(tx('Location & documents'), style: T.h1),
        Text(tx('Admin checks these to verify you'), style: T.small.copyWith(fontSize: 14)),
        const SizedBox(height: 16),
        KField(
          label: tx('Shop / warehouse address'),
          controller: _address,
          hint: tx('e.g. Kalimati, near the vegetable market'),
          icon: Icons.location_on_outlined,
          autofillHints: const [AutofillHints.streetAddressLine1],
          validator: (v) => (v ?? '').trim().length < 3 ? tx('Enter your shop or warehouse address.') : null,
        ),
        const SizedBox(height: 12),
        Text(tx('City'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        DropdownButtonFormField<Place>(
          initialValue: _city,
          isExpanded: true,
          decoration: kInput(hint: tx('Choose city'), icon: Icons.apartment_outlined),
          items: [
            for (final p in places)
              DropdownMenuItem(value: p, child: Text(p.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (p) => setState(() => _city = p),
        ),
        const SizedBox(height: 4),
        Text(tx('Buyers near this city see you first.'), style: T.tiny),
        const SizedBox(height: 12),
        KField(
          label: tx('PAN / VAT number'),
          controller: _panVat,
          hint: tx('9 digits'),
          icon: Icons.badge_outlined,
          keyboardType: TextInputType.number,
          validator: (v) =>
              RegExp(r'^\d{9}$').hasMatch((v ?? '').trim()) ? null : 'PAN / VAT number has 9 digits.',
        ),
        const SizedBox(height: 4),
        Text(tx('Issued by the Inland Revenue Department'), style: T.tiny),
        const SizedBox(height: 12),
        KField(
          label: tx('Firm / company registration no. (optional)'),
          controller: _regNo,
          hint: 'e.g. 123456/079/080',
          icon: Icons.description_outlined,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 16),
        Text(tx('Main categories'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (id, label) in _categories)
            FilterChip(
              label: Text(tx(label)),
              selected: _cats.contains(id),
              showCheckmark: true,
              checkmarkColor: K.crimson,
              selectedColor: K.crimsonSoft,
              backgroundColor: K.surface,
              side: BorderSide(color: _cats.contains(id) ? K.crimson : K.line2),
              labelStyle: TextStyle(
                fontWeight: _cats.contains(id) ? FontWeight.w800 : FontWeight.w600,
                color: _cats.contains(id) ? K.crimsonDark : K.ink,
              ),
              onSelected: (on) => setState(() => on ? _cats.add(id) : _cats.remove(id)),
            ),
        ]),
        const SizedBox(height: 16),
        Text(tx('Documents'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(tx('Photos of your certificates. Private — only Khoj admins see them to verify you.'), style: T.tiny),
        const SizedBox(height: 8),
        for (final (key, title, hint, req) in supplierDocTypes) ...[
          DocumentTile(
            title: title,
            hint: hint,
            required: req,
            bytes: _docs[key],
            onAdd: () async {
              final b = await pickDocumentPhoto(context);
              if (b != null && mounted) setState(() => _docs[key] = b);
            },
            onRemove: () => setState(() => _docs.remove(key)),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        Row(children: [
          Checkbox(value: _agree, activeColor: K.crimson, onChanged: (v) => setState(() => _agree = v ?? false)),
          Expanded(child: Text(tx('I agree to the Supplier terms and Privacy Policy'), style: T.small)),
        ]),
        if (_error != null) ...[const SizedBox(height: 6), ErrorBanner(_error!)],
        const SizedBox(height: 14),
        KButton(
          label: _busy ? tx('Uploading documents…') : tx('Submit for verification'),
          loading: _busy,
          onPressed: _submit,
        ),
      ]),
    );
  }
}

/// Nepal mobile (98/97/96 + 8 digits) or landline (01-XXXXXXX etc.).
String? _validateBusinessPhone(String? v) {
  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
  if (RegExp(r'^9[678]\d{8}$').hasMatch(digits)) return null;
  if (RegExp(r'^0\d{7,9}$').hasMatch(digits)) return null;
  return tx('Enter a Nepal mobile (98XXXXXXXX) or landline (01-XXXXXXX).');
}

class _StepTag extends StatelessWidget {
  const _StepTag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: T.label.copyWith(color: K.crimson));
}
