import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import 'admin_shell.dart';

/// The signed-in administrator's own profile: details, password and session.
class AdminProfileScreen extends StatelessWidget {
  const AdminProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final p = auth.profile;
    if (p == null) return const LoadingView();
    return AdminPage(
      crumb: 'My profile',
      title: 'My profile',
      children: [
        LayoutBuilder(builder: (context, box) {
          final left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _DetailsPanel(key: ValueKey(p.uid), name: p.name, phone: p.phone),
            const SizedBox(height: 16),
            const _PasswordPanel(),
          ]);
          final right = _AccountPanel(
            name: p.name,
            email: p.email.isNotEmpty ? p.email : (auth.user?.email ?? ''),
            since: p.createdAt ?? auth.user?.metadata.creationTime,
            lastLogin: auth.user?.metadata.lastSignInTime,
          );
          return box.maxWidth >= 920
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 3, child: left),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: right),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [right, const SizedBox(height: 16), left]);
        }),
      ],
    );
  }
}

String _date(DateTime? d) {
  if (d == null) return '—';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final l = d.toLocal();
  final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
  return '${l.day} ${m[l.month - 1]} ${l.year}, $h:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'AM' : 'PM'}';
}

class _AccountPanel extends StatelessWidget {
  const _AccountPanel({required this.name, required this.email, required this.since, required this.lastLogin});
  final String name;
  final String email;
  final DateTime? since;
  final DateTime? lastLogin;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 120, child: Text(label, style: T.small)),
            Expanded(child: Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: K.ink))),
          ]),
        );
    return AdminPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: KA.gold,
            child: Text(initialsOf(name), style: TextStyle(color: K.ink, fontWeight: FontWeight.w800, fontSize: 20)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: K.ink)),
              const SizedBox(height: 4),
              const AdminTag('Administrator', TagKind.green, icon: Icons.verified_user_outlined),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Divider(color: K.line, height: 1),
        const SizedBox(height: 6),
        row('Email', email.isEmpty ? '—' : email),
        row('Admin since', _date(since)),
        row('Last log-in', _date(lastLogin)),
        const SizedBox(height: 6),
        Text('Your email is your log-in and can only be changed in the Firebase console.', style: T.small),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: AdminButton('Log out', icon: Icons.logout, outlined: true, onPressed: () => context.read<AuthController>().signOut()),
        ),
      ]),
    );
  }
}

class _DetailsPanel extends StatefulWidget {
  const _DetailsPanel({super.key, required this.name, required this.phone});
  final String name;
  final String phone;

  @override
  State<_DetailsPanel> createState() => _DetailsPanelState();
}

class _DetailsPanelState extends State<_DetailsPanel> {
  late final _name = TextEditingController(text: widget.name);
  late final _phone = TextEditingController(text: widget.phone);
  String? _nameError;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    setState(() => _nameError = name.length < 2 ? 'Enter your name.' : null);
    if (_nameError != null) return;
    setState(() => _saving = true);
    try {
      await context.read<AuthController>().updateProfile({'name': name, 'phone': _phone.text.trim()});
      if (mounted) context.toast('Profile saved');
    } catch (e) {
      if (mounted) context.toast(firestoreError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AdminPanel(
        title: 'Your details',
        subtitle: 'Shown in the side menu and on admin notes.',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Label('Full name'),
          TextField(controller: _name, decoration: kInput(hint: 'e.g. Sanjay Karki', icon: Icons.person_outline)),
          if (_nameError != null) _ErrorText(_nameError!),
          const SizedBox(height: 12),
          _Label('Phone'),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: kInput(hint: '98XXXXXXXX', icon: Icons.phone_outlined),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: AdminButton(_saving ? 'Saving…' : 'Save details', icon: Icons.check, onPressed: _saving ? null : _save),
          ),
        ]),
      );
}

class _PasswordPanel extends StatefulWidget {
  const _PasswordPanel();

  @override
  State<_PasswordPanel> createState() => _PasswordPanelState();
}

class _PasswordPanelState extends State<_PasswordPanel> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _show = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    String? err;
    if (_current.text.isEmpty) {
      err = 'Enter your current password.';
    } else if (_next.text.length < 8) {
      err = 'Use at least 8 characters for the new password.';
    } else if (_next.text != _again.text) {
      err = 'The new passwords don’t match.';
    } else if (_next.text == _current.text) {
      err = 'Choose a password different from the current one.';
    }
    setState(() => _error = err);
    if (err != null) return;
    setState(() => _saving = true);
    final result = await context.read<AuthController>().changePassword(current: _current.text, next: _next.text);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = result;
    });
    if (result == null) {
      _current.clear();
      _next.clear();
      _again.clear();
      context.toast('Password changed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final eye = IconButton(
      tooltip: _show ? 'Hide passwords' : 'Show passwords',
      icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: K.muted),
      onPressed: () => setState(() => _show = !_show),
    );
    return AdminPanel(
      title: 'Change password',
      subtitle: 'Use at least 8 characters. You stay logged in after changing it.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Label('Current password'),
        TextField(controller: _current, obscureText: !_show, decoration: kInput(hint: 'Current password', icon: Icons.lock_outline, suffix: eye)),
        const SizedBox(height: 12),
        _Label('New password'),
        TextField(controller: _next, obscureText: !_show, decoration: kInput(hint: 'At least 8 characters', icon: Icons.lock_reset)),
        const SizedBox(height: 12),
        _Label('Confirm new password'),
        TextField(
          controller: _again,
          obscureText: !_show,
          decoration: kInput(hint: 'Type it again', icon: Icons.lock_reset),
          onSubmitted: (_) => _change(),
        ),
        if (_error != null) _ErrorText(_error!),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: AdminButton(_saving ? 'Changing…' : 'Change password', icon: Icons.key_outlined, onPressed: _saving ? null : _change),
        ),
      ]),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: K.ink)),
      );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: K.error)),
      );
}
