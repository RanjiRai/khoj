import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../services/account_db.dart';
import '../../core/tx.dart';

const supportEmail = 'support@khoj.com.np';
const supportPhone = '+9779800000000'; // TODO: put the real support number here
const legalUpdated = '15 Nov 2026';

/// Help & FAQ with contact options and links to About / Privacy / Terms.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget link(IconData icon, String key, String path) => ListTile(
          leading: Icon(icon, color: K.crimson),
          title: Text(context.tr(key), style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: Icon(Icons.chevron_right, color: K.muted2),
          onTap: () => context.push(path),
        );
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: context.tr('helpTitle')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (var i = 1; i <= 5; i++)
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  iconColor: K.crimson,
                  collapsedIconColor: K.muted,
                  title: Text(context.tr('faq${i}q'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  expandedAlignment: Alignment.centerLeft,
                  children: [Text(context.tr('faq${i}a'), style: T.body)],
                ),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        Text(context.tr('contactUs').toUpperCase(), style: T.label),
        const SizedBox(height: 6),
        KCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('contactSub'), style: T.body),
            Text(context.tr('supportHours'), style: T.small),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: KButton(
                  label: context.tr('emailUs'),
                  icon: Icons.mail_outline,
                  height: 46,
                  style: KButtonStyle.outline,
                  onPressed: () async {
                    final st = await AccountDb.instance.settings().first;
                    await launchUrl(Uri(scheme: 'mailto', path: st.supportEmail, query: 'subject=Khoj%20help'));
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KButton(
                  label: context.tr('callUs'),
                  icon: Icons.call_outlined,
                  height: 46,
                  style: KButtonStyle.outline,
                  onPressed: () async {
                    final st = await AccountDb.instance.settings().first;
                    await launchUrl(Uri(scheme: 'tel', path: st.supportPhone.isEmpty ? supportPhone : st.supportPhone));
                  },
                ),
              ),
            ]),
            const SizedBox(height: 10),
            KButton(
              label: tx('Send us a message'),
              icon: Icons.edit_note,
              height: 46,
              onPressed: () => context.push('/support'),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Text(context.tr('legal').toUpperCase(), style: T.label),
        const SizedBox(height: 6),
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            link(Icons.info_outline, 'aboutKhoj', '/info/about'),
            link(Icons.privacy_tip_outlined, 'privacy', '/info/privacy'),
            link(Icons.description_outlined, 'terms', '/info/terms'),
          ]),
        ),
      ]),
    );
  }
}

/// About Khoj.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: K.cream,
        appBar: KAppBar(title: context.tr('aboutKhoj')),
        body: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 28), children: [
          const Center(child: KhojLogo(size: 88)),
          const SizedBox(height: 14),
          Center(child: Text('Khoj · खोज', style: T.h1)),
          Center(child: Text(context.tr('tagline'), style: T.small, textAlign: TextAlign.center)),
          const SizedBox(height: 22),
          Text(context.tr('aboutBody'), style: T.body.copyWith(fontSize: 16)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: K.crimsonSoft, borderRadius: K.r16),
            child: Text(context.tr('aboutMission'),
                style: TextStyle(color: K.crimsonDark, fontWeight: FontWeight.w800, fontSize: 15, height: 1.4)),
          ),
          const SizedBox(height: 22),
          Center(child: Text('Version 1.0 · Made in Nepal 🇳🇵', style: T.tiny)),
        ]),
      );
}

/// Privacy policy or Terms of use ([kind] = 'privacy' | 'terms').
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.kind});
  final String kind;

  @override
  Widget build(BuildContext context) {
    final body = context.tr(kind == 'privacy' ? 'privacyBody' : 'termsBody');
    final paragraphs = body.split('\n\n');
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: context.tr(kind), subtitle: '${context.tr('lastUpdated')}: $legalUpdated'),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
        Container(
          padding: const EdgeInsets.all(10),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(color: K.ochreSoft, borderRadius: K.r12),
          child: Text(context.tr('legalDraft'), style: TextStyle(color: K.ochreText, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
        for (final p in paragraphs) ...[
          _Paragraph(p),
          const SizedBox(height: 14),
        ],
        Text('Khoj · $supportEmail', style: T.small),
      ]),
    );
  }
}

/// "Heading: text" → bold heading + text.
class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final i = text.indexOf(':');
    if (i <= 0 || i > 40) return Text(text, style: T.body);
    return Text.rich(TextSpan(style: T.body, children: [
      TextSpan(text: text.substring(0, i + 1), style: TextStyle(fontWeight: FontWeight.w800, color: K.ink)),
      TextSpan(text: text.substring(i + 1)),
    ]));
  }
}
