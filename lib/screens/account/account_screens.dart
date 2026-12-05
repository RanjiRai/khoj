import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../core/tx.dart';
import '../../models/models.dart';
import '../../services/account_db.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../../widgets/supplier_media.dart' show pickBusinessPhoto;
import '../../widgets/user_avatar.dart';
import '../auth/auth_header.dart' show ErrorBanner;

/// City names for pickers: "Kathmandu", "Lalitpur", "Pokhara", …
List<String> get khojCities {
  final set = <String>{};
  for (final p in places) {
    set.add(p.name.split(',').last.trim());
  }
  return set.toList()..sort();
}

String? _phoneError(String? v) {
  final d = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (d.isEmpty) return null; // optional
  final ok = RegExp(r'^9[78]\d{8}$').hasMatch(d) || RegExp(r'^0\d{6,9}$').hasMatch(d);
  return ok ? null : tx('Enter a Nepal mobile (98XXXXXXXX) or landline (01-XXXXXXX).');
}

// =================================================================== Edit profile (+ photo)
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _area = TextEditingController();
  String? _city;
  bool _loaded = false;
  bool _saving = false;
  bool _photoBusy = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    final p = context.read<AuthController>().profile;
    if (p == null) return;
    _name.text = p.name;
    _phone.text = p.phone;
    _area.text = p.area;
    _city = khojCities.contains(p.city) ? p.city : null;
    _loaded = true;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _photo(AppUser p) async {
    final has = p.photoVersion > 0;
    String? choice = 'change';
    if (has) {
      choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: K.cream,
        showDragHandle: true,
        builder: (s) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: Icon(Icons.image_outlined, color: K.crimson),
              title: Text(tx('Change photo'), style: T.h3),
              onTap: () => Navigator.pop(s, 'change'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: K.error),
              title: Text(tx('Remove photo'), style: T.h3.copyWith(color: K.error)),
              onTap: () => Navigator.pop(s, 'remove'),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      );
    }
    if (choice == null || !mounted) return;
    Uint8List? bytes;
    if (choice == 'change') {
      bytes = await pickBusinessPhoto(context, cover: false, hint: tx('A clear photo of your face works best.'), maxBytes: 350000);
      if (bytes == null || !mounted) return;
    }
    setState(() => _photoBusy = true);
    try {
      final next = p.photoVersion + 1;
      if (bytes != null) UserPhotoCache.remember(p.uid, next, bytes);
      await AccountDb.instance.saveUserPhoto(bytes, nextVersion: next);
      if (mounted) context.toast(bytes == null ? tx('Photo removed') : tx('Profile photo updated'));
    } catch (e) {
      if (mounted) context.toast(firestoreError(e), error: true);
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await context.read<AuthController>().updateProfile({
        'name': _name.text.trim(),
        'phone': _phone.text.replaceAll(RegExp(r'[^0-9]'), ''),
        'city': _city ?? '',
        'area': _area.text.trim(),
      });
      await FirebaseAuth.instance.currentUser?.updateDisplayName(_name.text.trim());
      if (!mounted) return;
      context.toast(tx('Profile saved'));
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = firestoreError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AuthController>().profile;
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Edit profile')),
      body: p == null
          ? const LoadingView()
          : Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
                Center(
                  child: Semantics(
                    button: true,
                    label: tx('Change photo'),
                    child: GestureDetector(
                      onTap: _photoBusy ? null : () => _photo(p),
                      child: Stack(clipBehavior: Clip.none, children: [
                        UserAvatar(p, size: 104),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(color: K.inkBg, shape: BoxShape.circle, border: Border.all(color: K.cream, width: 3)),
                            alignment: Alignment.center,
                            child: _photoBusy
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2, color: K.white))
                                : const Icon(Icons.photo_camera_outlined, size: 18, color: K.white),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: _photoBusy ? null : () => _photo(p),
                    child: Text(p.photoVersion > 0 ? tx('Change photo') : tx('Add a photo'),
                        style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(height: 8),
                KField(
                  label: tx('Full name'),
                  controller: _name,
                  icon: Icons.person_outline,
                  validator: (v) => (v ?? '').trim().length < 2 ? tx('Enter your name.') : null,
                ),
                const SizedBox(height: 12),
                KField(
                  label: tx('Phone'),
                  controller: _phone,
                  icon: Icons.phone_outlined,
                  prefixText: '+977 ',
                  keyboardType: TextInputType.phone,
                  validator: _phoneError,
                ),
                const SizedBox(height: 12),
                Text(tx('Email'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: K.ink)),
                const SizedBox(height: 4),
                Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(color: K.chipBg, borderRadius: K.r14),
                  child: Row(children: [
                    Icon(Icons.mail_outline, size: 20, color: K.muted),
                    const SizedBox(width: 10),
                    Expanded(child: Text(p.email, style: TextStyle(fontSize: 16, color: K.muted))),
                    Icon(Icons.lock_outline, size: 16, color: K.muted),
                  ]),
                ),
                const SizedBox(height: 4),
                Text(tx('Your email is your log-in and cannot be changed here.'), style: T.tiny),
                const SizedBox(height: 12),
                Text(tx('City'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: K.ink)),
                const SizedBox(height: 4),
                DropdownButtonFormField<String>(
                  initialValue: _city,
                  isExpanded: true,
                  decoration: kInput(hint: tx('Choose city'), icon: Icons.apartment_outlined),
                  items: [for (final c in khojCities) DropdownMenuItem(value: c, child: Text(c))],
                  onChanged: (v) => setState(() => _city = v),
                ),
                const SizedBox(height: 12),
                KField(label: tx('Area / tole'), controller: _area, icon: Icons.location_on_outlined, hint: tx('e.g. Balkhu')),
                if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
                const SizedBox(height: 20),
                KButton(label: _saving ? tx('Saving…') : tx('Save changes'), loading: _saving, onPressed: _save),
              ]),
            ),
    );
  }
}

// =================================================================== Account settings
class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final p = auth.profile;
    final usesPassword = auth.user?.providerData.any((x) => x.providerId == 'password') ?? true;
    Widget row(IconData icon, String title, {String? value, VoidCallback? onTap, Color? color}) => ListTile(
          leading: Icon(icon, color: color ?? K.crimson),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: color ?? K.ink)),
          subtitle: value == null ? null : Text(value, style: T.small),
          trailing: onTap == null ? null : Icon(Icons.chevron_right, color: K.muted2),
          onTap: onTap,
        );
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Account settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            row(Icons.person_outline, tx('Edit profile'), value: p?.name, onTap: () => context.push('/account/edit')),
            row(Icons.mail_outline, tx('Email'), value: p?.email ?? auth.user?.email ?? ''),
            row(Icons.lock_outline, tx('Change password'),
                value: usesPassword ? null : tx('You log in with Google'),
                onTap: usesPassword ? () => context.push('/account/password') : null),
            row(Icons.calendar_today_outlined, tx('Member since'),
                value: p?.createdAt == null ? '—' : '${p!.createdAt!.day}/${p.createdAt!.month}/${p.createdAt!.year}'),
          ]),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(tx('DANGER ZONE'), style: T.label.copyWith(color: K.error)),
        ),
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: row(Icons.delete_forever_outlined, tx('Delete account'),
              value: tx('Removes your profile, saved items and addresses'),
              color: K.error,
              onTap: () => showDeleteAccountDialog(context, usesPassword: usesPassword)),
        ),
        const SizedBox(height: 10),
        Text(
          tx('Enquiries you already sent stay with the supplier so they can keep their records.'),
          style: T.tiny,
        ),
      ]),
    );
  }
}

Future<void> showDeleteAccountDialog(BuildContext context, {required bool usesPassword}) async {
  final pass = TextEditingController();
  String? error;
  var busy = false;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (d) => StatefulBuilder(
      builder: (d, setD) => AlertDialog(
        title: Text(tx('Delete your account?')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tx('This cannot be undone. Your profile, photo, saved items, addresses and notifications are deleted.'),
              style: T.body),
          if (usesPassword) ...[
            const SizedBox(height: 14),
            TextField(
              controller: pass,
              obscureText: true,
              decoration: kInput(hint: tx('Enter your password'), icon: Icons.lock_outline),
            ),
          ] else ...[
            const SizedBox(height: 10),
            Text(tx('You will be asked to confirm with Google.'), style: T.small),
          ],
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: TextStyle(color: K.error, fontWeight: FontWeight.w700)),
          ],
        ]),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(d), child: Text(tx('Cancel'))),
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    setD(() {
                      busy = true;
                      error = null;
                    });
                    final err = await AccountDb.instance.deleteBuyerAccount(password: usesPassword ? pass.text : null);
                    if (err != null) {
                      setD(() {
                        busy = false;
                        error = tx(err);
                      });
                      return;
                    }
                    if (d.mounted) Navigator.pop(d);
                    if (context.mounted) {
                      context.toast(tx('Your account was deleted'));
                      context.go('/login');
                    }
                  },
            child: Text(busy ? tx('Deleting…') : tx('Delete'), style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    ),
  );
  pass.dispose();
}

// =================================================================== Change password (buyers & suppliers)
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    final err = await context.read<AuthController>().changePassword(current: _current.text, next: _next.text);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = tx(err);
      });
      return;
    }
    context.toast(tx('Password changed'));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final usesPassword = auth.user?.providerData.any((x) => x.providerId == 'password') ?? true;
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Change password')),
      body: !usesPassword
          ? MessageView(
              icon: Icons.lock_outline,
              title: tx('You log in with Google'),
              message: tx('Your password is managed by your Google account.'),
            )
          : Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
                Text(tx('Use at least 8 characters, mixing letters and numbers.'), style: T.small),
                const SizedBox(height: 14),
                KField(
                  label: tx('Current password'),
                  controller: _current,
                  password: true,
                  icon: Icons.lock_outline,
                  validator: (v) => (v ?? '').isEmpty ? tx('Enter your current password.') : null,
                ),
                const SizedBox(height: 12),
                KField(
                  label: tx('New password'),
                  controller: _next,
                  password: true,
                  icon: Icons.lock_reset,
                  validator: (v) {
                    final s = v ?? '';
                    if (s.length < 8) return tx('Use at least 8 characters.');
                    if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) return tx('Mix letters and numbers.');
                    if (s == _current.text) return tx('Choose a password different from the current one.');
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                KField(
                  label: tx('Confirm new password'),
                  controller: _again,
                  password: true,
                  icon: Icons.lock_reset,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  validator: (v) => v != _next.text ? tx('The new passwords don’t match.') : null,
                ),
                if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
                const SizedBox(height: 20),
                KButton(label: _busy ? tx('Saving…') : tx('Change password'), loading: _busy, onPressed: _save),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: () async {
                      final email = auth.user?.email ?? '';
                      final err = await context.read<AuthController>().sendReset(email);
                      if (context.mounted) context.toast(err ?? '${tx('We sent a password-change link to')} $email');
                    },
                    child: Text(tx('Forgot your current password?'), style: TextStyle(color: K.crimson, fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            ),
    );
  }
}
