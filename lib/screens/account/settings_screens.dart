import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../core/tx.dart';
import '../../models/models.dart';
import '../../services/account_db.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../../widgets/extras_widgets.dart';
import '../auth/auth_header.dart' show ErrorBanner;

Widget _row(IconData icon, String title, {String? value, VoidCallback? onTap, Widget? trailing}) => ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: K.crimsonSoft, borderRadius: BorderRadius.circular(11)),
        child: Icon(icon, color: K.crimson, size: 19),
      ),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: K.ink)),
      subtitle: value == null ? null : Text(value, style: T.small),
      trailing: trailing ?? (onTap == null ? null : Icon(Icons.chevron_right, color: K.muted2)),
      onTap: onTap,
    );

Widget _group(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
      child: Text(title, style: T.label),
    );

// =================================================================== Settings (buyer)
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final muted = app.mutedNotifGroups.length;
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 28), children: [
        _group(tx('ACCOUNT')),
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            _row(Icons.manage_accounts_outlined, tx('Account settings'), onTap: () => context.push('/account/settings')),
            _row(Icons.home_work_outlined, tx('Saved addresses'), onTap: () => context.push('/account/addresses')),
            _row(Icons.location_on_outlined, tx('Delivery location'),
                value: app.placeLabel(), onTap: () => context.push('/location?fromSettings=1')),
          ]),
        ),
        _group(tx('PREFERENCES')),
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            _row(Icons.translate, 'Language · भाषा', value: app.isNepali ? 'नेपाली' : 'English', trailing: const LangPill()),
            _row(Icons.dark_mode_outlined, tx('Theme'), value: themeLabel(context), onTap: () => showThemePicker(context)),
            _row(Icons.notifications_none, tx('Notification preferences'),
                value: muted == 0 ? tx('All on') : '$muted ${tx('turned off')}',
                onTap: () => context.push('/settings/notifications')),
          ]),
        ),
        _group(tx('HELP')),
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            _row(Icons.help_outline, tx('Help & FAQ'), onTap: () => context.push('/info/help')),
            _row(Icons.support_agent, tx('Contact support'), onTap: () => context.push('/support')),
            _row(Icons.info_outline, tx('About Khoj'), onTap: () => context.push('/info/about')),
            _row(Icons.privacy_tip_outlined, tx('Privacy policy'), onTap: () => context.push('/info/privacy')),
            _row(Icons.description_outlined, tx('Terms of use'), onTap: () => context.push('/info/terms')),
          ]),
        ),
        const SizedBox(height: 16),
        Text('Khoj 1.0', textAlign: TextAlign.center, style: T.tiny),
      ]),
    );
  }
}

// =================================================================== Notification preferences (buyers & suppliers)
class NotificationPrefsScreen extends StatelessWidget {
  const NotificationPrefsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final role = context.watch<AuthController>().profile?.role;
    final supplier = role == Role.supplier;
    Widget sw(String group, IconData icon, String title, String sub) => SwitchListTile(
          value: app.notifGroupOn(group),
          onChanged: (v) => app.setNotifGroup(group, v),
          activeThumbColor: K.crimson,
          secondary: Icon(icon, color: K.crimson),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: K.ink)),
          subtitle: Text(sub, style: T.small),
        );
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Notification preferences')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
        Text(tx('Choose which in-app notifications you want to see on this phone.'), style: T.small),
        const SizedBox(height: 12),
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            sw(
              'enquiries',
              Icons.chat_bubble_outline,
              tx('Enquiries & replies'),
              supplier
                  ? tx('New enquiries, buyer messages and accepted quotes')
                  : tx('Supplier replies, quotes and messages'),
            ),
            sw('reviews', Icons.star_outline_rounded, tx('Reviews'),
                supplier ? tx('When a buyer reviews your business') : tx('Reminders and updates about reviews')),
            sw(
              'account',
              Icons.verified_user_outlined,
              tx('Account & listings'),
              supplier ? tx('Verification status and listings hidden by Khoj') : tx('Important updates about your account'),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: K.blueSoft, borderRadius: K.r14),
          child: Text(
            tx('SMS and email alerts are not available yet. Turned-off notifications are still kept and appear again when you switch them back on.'),
            style: TextStyle(fontSize: 13, height: 1.35, color: K.blue, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}

// =================================================================== Contact support
class ContactSupportScreen extends StatefulWidget {
  const ContactSupportScreen({super.key});

  @override
  State<ContactSupportScreen> createState() => _ContactSupportScreenState();
}

class _ContactSupportScreenState extends State<ContactSupportScreen> {
  static const _topics = ['Enquiry or supplier problem', 'Account or log-in', 'Wrong price or listing', 'Report a supplier', 'Something else'];
  final _form = GlobalKey<FormState>();
  final _message = TextEditingController();
  String _topic = _topics.first;
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    final p = context.read<AuthController>().profile;
    setState(() => _busy = true);
    try {
      await AccountDb.instance.sendSupport(
        name: p?.name ?? '',
        email: p?.email ?? '',
        phone: p?.phone ?? '',
        role: p?.role.name ?? 'buyer',
        topic: _topic,
        message: _message.text,
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _sent = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = firestoreError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppSettings>(
      stream: AccountDb.instance.settings(),
      builder: (context, snap) {
        final st = snap.data ?? const AppSettings();
        return Scaffold(
          backgroundColor: K.cream,
          appBar: KAppBar(title: tx('Contact support'), subtitle: tx('We usually reply within one working day')),
          body: _sent
              ? MessageView(
                  icon: Icons.mark_email_read_outlined,
                  title: tx('Message sent'),
                  message: tx('Thank you. The Khoj team will reply by email or phone.'),
                  action: tx('Done'),
                  onAction: () => context.pop(),
                )
              : Form(
                  key: _form,
                  child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
                    Row(children: [
                      if (st.supportPhone.isNotEmpty) ...[
                        Expanded(
                          child: KButton(
                            label: tx('Call'),
                            icon: Icons.call_outlined,
                            height: 46,
                            style: KButtonStyle.outline,
                            onPressed: () => launchUrl(Uri(scheme: 'tel', path: st.supportPhone)),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: KButton(
                          label: tx('Email'),
                          icon: Icons.mail_outline,
                          height: 46,
                          style: KButtonStyle.outline,
                          onPressed: () => launchUrl(Uri(scheme: 'mailto', path: st.supportEmail, query: 'subject=Khoj%20help')),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 18),
                    Text(tx('Or send us a message'), style: T.h3),
                    const SizedBox(height: 10),
                    Text(tx('Topic'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: K.ink)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final t in _topics)
                        ChoiceChip(
                          label: Text(tx(t)),
                          selected: _topic == t,
                          selectedColor: K.crimsonSoft,
                          labelStyle: TextStyle(
                            color: _topic == t ? K.crimson : K.ink,
                            fontWeight: _topic == t ? FontWeight.w800 : FontWeight.w600,
                          ),
                          onSelected: (_) => setState(() => _topic = t),
                        ),
                    ]),
                    const SizedBox(height: 14),
                    KField(
                      label: tx('Message'),
                      controller: _message,
                      hint: tx('Tell us what happened. Add the supplier or material name if it helps.'),
                      maxLines: 6,
                      textInputAction: TextInputAction.newline,
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (t.length < 10) return tx('Write a little more so we can help (at least 10 characters).');
                        if (t.length > 2000) return tx('Keep it under 2000 characters.');
                        return null;
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(tx('Your name, email and phone are sent with the message so we can reply.'), style: T.tiny),
                    if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
                    const SizedBox(height: 18),
                    KButton(label: _busy ? tx('Sending…') : tx('Send message'), icon: Icons.send, loading: _busy, onPressed: _send),
                  ]),
                ),
        );
      },
    );
  }
}

/// Banner on the buyer home screen with the admin's announcement (Settings → Announcement).
class AnnouncementBanner extends StatelessWidget {
  const AnnouncementBanner({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<AppSettings>(
        stream: AccountDb.instance.settings(),
        builder: (context, snap) {
          final text = snap.data?.announcement ?? '';
          if (text.isEmpty) return const SizedBox.shrink();
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: K.ochreSoft, borderRadius: K.r14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.campaign_outlined, color: K.ochreText, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: TextStyle(color: K.ochreText, fontWeight: FontWeight.w700, height: 1.35))),
            ]),
          );
        },
      );
}
