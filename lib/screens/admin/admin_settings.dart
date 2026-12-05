import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../services/account_db.dart';
import '../../widgets/common.dart';
import 'admin_shell.dart';

/// Marketplace settings (settings/app) plus the Contact-support inbox.
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _announcement = TextEditingController();
  bool _allowSignup = true;
  bool _requireDocs = true;
  bool _loaded = false;
  bool _saving = false;
  String _supportFilter = 'open';

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _announcement.dispose();
    super.dispose();
  }

  void _fill(AppSettings s) {
    if (_loaded) return;
    _name.text = s.marketplaceName;
    _email.text = s.supportEmail;
    _phone.text = s.supportPhone;
    _announcement.text = s.announcement;
    _allowSignup = s.allowSupplierSignup;
    _requireDocs = s.requireDocuments;
    _loaded = true;
  }

  Future<void> _save() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      context.toast('Enter a valid support email.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await AccountDb.instance.saveSettings({
        'marketplaceName': _name.text.trim().isEmpty ? 'Khoj' : _name.text.trim(),
        'supportEmail': email,
        'supportPhone': _phone.text.trim(),
        'announcement': _announcement.text.trim(),
        'allowSupplierSignup': _allowSignup,
        'requireDocuments': _requireDocs,
      });
      if (mounted) context.toast('Settings saved. The apps update straight away.');
    } catch (e) {
      if (mounted) context.toast(firestoreError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 4, top: 10),
        child: Text(t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: K.ink)),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppSettings>(
      stream: AccountDb.instance.settings(),
      builder: (context, snap) {
        if (!snap.hasData) return const LoadingView();
        _fill(snap.data!);
        final updated = snap.data!.updatedAt;
        return AdminPage(
          crumb: 'Settings',
          title: 'Settings',
          actions: [
            AdminButton(_saving ? 'Saving…' : 'Save changes', icon: Icons.check, onPressed: _saving ? null : _save),
          ],
          children: [
            Text('Platform settings', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: K.ink)),
            Text(
              updated == null
                  ? 'Manage operations, permissions and marketplace rules.'
                  : 'Last saved ${DateFormat('d MMM yyyy, h:mm a').format(updated)}',
              style: T.small,
            ),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, box) {
              final platform = AdminPanel(
                title: 'Platform',
                subtitle: 'Marketplace name and support contacts shown in the apps',
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _label('Marketplace name'),
                  TextField(controller: _name, decoration: kInput(hint: 'Khoj', icon: Icons.storefront_outlined)),
                  _label('Support email'),
                  TextField(controller: _email, decoration: kInput(hint: 'support@khoj.com.np', icon: Icons.mail_outline)),
                  _label('Support phone'),
                  TextField(controller: _phone, decoration: kInput(hint: '01-XXXXXXX', icon: Icons.phone_outlined)),
                  _label('Announcement banner (buyer home, leave empty to hide)'),
                  TextField(
                    controller: _announcement,
                    maxLines: 2,
                    maxLength: 160,
                    decoration: kInput(hint: 'e.g. Dashain holidays: suppliers may reply slower until 15 Oct.'),
                  ),
                ]),
              );
              final rules = Column(children: [
                AdminPanel(
                  title: 'Supplier verification',
                  subtitle: 'Sign-up and document rules',
                  child: Column(children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _allowSignup,
                      activeThumbColor: K.crimson,
                      onChanged: (v) => setState(() => _allowSignup = v),
                      title: Text('Allow new supplier sign-ups', style: TextStyle(fontWeight: FontWeight.w700, color: K.ink)),
                      subtitle: Text('Turn off to pause new supplier accounts.', style: T.small),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _requireDocs,
                      activeThumbColor: K.crimson,
                      onChanged: (v) => setState(() => _requireDocs = v),
                      title: Text('Require registration & PAN/VAT photos', style: TextStyle(fontWeight: FontWeight.w700, color: K.ink)),
                      subtitle: Text('New suppliers must upload both documents to sign up.', style: T.small),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                AdminPanel(
                  title: 'Shortcuts',
                  child: Column(children: [
                    _Link(Icons.grid_view_outlined, 'Category settings', 'Featured categories, order and visibility',
                        () => context.go('/admin/categories')),
                    _Link(Icons.people_outline, 'User permissions', 'See every account and its role', () => context.go('/admin/users')),
                    _Link(Icons.person_outline, 'My admin profile', 'Name, phone and password', () => context.go('/admin/profile')),
                  ]),
                ),
              ]);
              return box.maxWidth >= 920
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: platform),
                      const SizedBox(width: 14),
                      Expanded(child: rules),
                    ])
                  : Column(children: [platform, const SizedBox(height: 14), rules]);
            }),
            const SizedBox(height: 14),
            StreamBuilder<List<SupportMessage>>(
              stream: AccountDb.instance.supportMessages(),
              builder: (context, ms) {
                final all = ms.data ?? const <SupportMessage>[];
                final open = all.where((m) => m.status == 'open').length;
                final shown = all.where((m) => _supportFilter == 'all' || m.status == _supportFilter).toList();
                return AdminPanel(
                  title: 'Support messages',
                  subtitle: 'Sent from Contact support in the apps · $open open',
                  trailing: AdminFilterChips(
                    options: [('open', 'Open ($open)'), ('resolved', 'Resolved'), ('all', 'All (${all.length})')],
                    value: _supportFilter,
                    onChanged: (v) => setState(() => _supportFilter = v),
                  ),
                  child: ms.hasError
                      ? Text(firestoreError(ms.error), style: TextStyle(color: K.error))
                      : shown.isEmpty
                          ? Text('No messages here.', style: T.body)
                          : Column(children: [for (final m in shown) _SupportTile(m)]),
                );
              },
            ),
            const SizedBox(height: 14),
            AdminPanel(
              title: 'Language, region & system',
              child: Wrap(spacing: 28, runSpacing: 10, children: [
                _Info('Languages', 'English · नेपाली'),
                _Info('Currency', 'NPR (Nepalese rupee)'),
                _Info('Time zone', 'Asia/Kathmandu (UTC+5:45)'),
                _Info('App version', 'Khoj 1.0'),
                _Info('Backend', 'Firebase · Spark (free) plan'),
                _Info('Email / SMS alerts', 'Needs the Blaze plan (in-app alerts work)'),
              ]),
            ),
          ],
        );
      },
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.icon, this.title, this.sub, this.onTap);
  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: K.crimsonSoft, borderRadius: K.r12),
          child: Icon(icon, color: K.crimson, size: 20),
        ),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: K.ink)),
        subtitle: Text(sub, style: T.small),
        trailing: Icon(Icons.chevron_right, color: K.muted2),
        onTap: onTap,
      );
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 260,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: T.small),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, color: K.ink)),
        ]),
      );
}

class _SupportTile extends StatelessWidget {
  const _SupportTile(this.m);
  final SupportMessage m;

  @override
  Widget build(BuildContext context) {
    final open = m.status == 'open';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: K.line))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(m.topic, style: TextStyle(fontWeight: FontWeight.w800, color: K.ink)),
              AdminTag(open ? 'Open' : 'Resolved', open ? TagKind.gold : TagKind.green),
              Text(m.createdAt == null ? '' : timeAgo(m.createdAt), style: T.tiny),
            ]),
            const SizedBox(height: 4),
            Text(m.message, style: TextStyle(fontSize: 14.5, height: 1.4, color: K.ink)),
            const SizedBox(height: 4),
            SelectableText(
              [m.name, m.role, m.email, if (m.phone.isNotEmpty) '+977 ${m.phone}'].where((e) => e.isNotEmpty).join(' · '),
              style: T.small,
            ),
          ]),
        ),
        const SizedBox(width: 10),
        AdminButton(
          open ? 'Mark resolved' : 'Reopen',
          outlined: !open,
          onPressed: () async {
            try {
              await AccountDb.instance.setSupportStatus(m.id, open ? 'resolved' : 'open');
            } catch (e) {
              if (context.mounted) context.toast(firestoreError(e), error: true);
            }
          },
        ),
      ]),
    );
  }
}
