import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/tx.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../buyer/profile_screen.dart' show confirmLogout;
import 'documents.dart';

/// Shows where the supplier's verification stands: pending, verified or suspended.
/// It updates live — when an admin verifies the business, this screen changes by itself.
class VerificationScreen extends StatelessWidget {
  const VerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final sid = auth.profile?.supplierId ?? auth.user?.uid ?? '';

    return Scaffold(
      backgroundColor: K.cream,
      body: SafeArea(
        child: StreamBuilder<Supplier?>(
          stream: Db.instance.supplier(sid),
          builder: (context, snap) {
            if (snap.hasError) {
              return MessageView(icon: Icons.cloud_off, title: tx('Could not load'), message: firestoreError(snap.error));
            }
            if (!snap.hasData) return const LoadingView();
            final s = snap.data;
            if (s == null) {
              return MessageView(
                icon: Icons.storefront_outlined,
                title: tx('Business profile not found'),
                message: tx('We could not find the business linked to this login. Contact Khoj support.'),
                action: context.tr('logOut'),
                onAction: () => confirmLogout(context),
              );
            }
            return switch (s.verification) {
              'verified' => _Verified(s),
              'suspended' => _Suspended(s),
              _ => _Pending(s),
            };
          },
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ pending
class _Pending extends StatelessWidget {
  const _Pending(this.s);
  final Supplier s;

  @override
  Widget build(BuildContext context) {
    final created = s.createdAt;
    final createdText = created == null ? tx('Just now') : DateFormat('d MMM yyyy · h:mm a').format(created);
    final expected = created == null ? null : _addWorkingDays(created, 2);

    return ListView(padding: const EdgeInsets.fromLTRB(24, 20, 24, 24), children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: K.ochreSoft, borderRadius: BorderRadius.circular(20)),
          child: Icon(Icons.hourglass_top_rounded, color: K.ochreText, size: 32),
        ),
      ),
      const SizedBox(height: 16),
      Text(tx('Your account is under verification'), style: T.h1),
      const SizedBox(height: 2),
      Text('तपाईंको खाता प्रमाणीकरण हुँदैछ', style: T.small),
      const SizedBox(height: 12),
      Text.rich(
        TextSpan(style: T.body, children: [
          TextSpan(text: tx('Thanks, ')),
          TextSpan(text: s.name, style: TextStyle(fontWeight: FontWeight.w800, color: K.ink)),
          TextSpan(text: tx('. Our team is checking your details. This usually takes ')),
          TextSpan(text: tx('1–2 working days'), style: TextStyle(fontWeight: FontWeight.w800, color: K.ink)),
          TextSpan(text: tx('. Until then, buyers see a “Verification pending” label on your listings.')),
        ]),
      ),
      const SizedBox(height: 20),
      KCard(
        child: Column(children: [
          _TimelineRow(state: _Dot.done, title: tx('Account created'), sub: createdText),
          _TimelineRow(
            state: _Dot.done,
            title: tx('Details submitted'),
            sub: [
              'PAN / VAT ${s.panVat.isEmpty ? '—' : s.panVat}',
              if (s.regNo.isNotEmpty) 'Reg. ${s.regNo}',
              hasRequiredDocs(s)
                  ? 'Documents: ${s.documents.map((d) => d == 'panVat' ? 'PAN / VAT' : d == 'registration' ? tx('Registration') : tx('Other')).join(', ')}'
                  : tx('Documents missing'),
            ].join(' · '),
          ),
          _TimelineRow(
            state: _Dot.active,
            title: tx('Admin review — in progress'),
            sub: expected == null ? '${tx('We will call')} ${s.businessPhone}' : '${tx('Expected by')} ${DateFormat('EEE, d MMM').format(expected)}',
          ),
          _TimelineRow(state: _Dot.todo, title: tx('Verified'), sub: tx('Verified badge on your profile and listings'), last: true),
        ]),
      ),
      const SizedBox(height: 16),
      Text(tx('WE’LL INFORM YOU'), style: T.label),
      const SizedBox(height: 8),
      KCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(children: [
          _InfoRow(icon: Icons.phone_outlined, title: tx('Phone call'), sub: '+977 ${s.businessPhone}'),
          Divider(height: 1, color: K.line),
          _InfoRow(icon: Icons.mail_outline, title: tx('Email'), sub: s.email),
          Divider(height: 1, color: K.line),
          _InfoRow(icon: Icons.notifications_none, title: tx('In the app'), sub: tx('This screen updates by itself')),
        ]),
      ),
      if (!hasRequiredDocs(s)) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: K.ochreSoft, borderRadius: K.r14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tx('Upload your documents'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: K.ochreText)),
            const SizedBox(height: 2),
            Text(tx('Khoj needs your registration and PAN / VAT certificates to verify your business.'),
                style: TextStyle(fontSize: 13, color: K.ochreText)),
            const SizedBox(height: 10),
            KButton(
              label: tx('Upload documents'),
              icon: Icons.upload_outlined,
              height: 44,
              onPressed: () => context.push('/sp/documents'),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 22),
      KButton(label: tx('Go to supplier portal'), icon: Icons.arrow_forward, onPressed: () => context.canPop() ? context.pop() : context.go('/sp/home')),
      const SizedBox(height: 10),
      KButton(label: context.tr('logOut'), style: KButtonStyle.outline, onPressed: () => confirmLogout(context)),
    ]);
  }
}

// ------------------------------------------------------------------ verified
class _Verified extends StatelessWidget {
  const _Verified(this.s);
  final Supplier s;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const Spacer(),
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: K.greenSoft, shape: BoxShape.circle),
            child: Icon(Icons.verified, color: K.green, size: 44),
          ),
          const SizedBox(height: 18),
          Text(tx('You’re verified!'), style: T.h1, textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Text('तपाईंको खाता प्रमाणित भयो', style: T.small),
          const SizedBox(height: 10),
          Text(
            '${s.name} ${tx('now shows a Verified badge on its profile and listings. Buyers trust verified suppliers more.')}',
            style: T.body,
            textAlign: TextAlign.center,
          ),
          const Spacer(),
          KButton(label: tx('Go to supplier portal'), icon: Icons.arrow_forward, onPressed: () => context.canPop() ? context.pop() : context.go('/sp/home')),
          const SizedBox(height: 10),
          KButton(label: context.tr('logOut'), style: KButtonStyle.outline, onPressed: () => confirmLogout(context)),
        ]),
      );
}

// ------------------------------------------------------------------ suspended
class _Suspended extends StatelessWidget {
  const _Suspended(this.s);
  final Supplier s;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const Spacer(),
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: K.errorSoft, shape: BoxShape.circle),
            child: Icon(Icons.block, color: K.error, size: 40),
          ),
          const SizedBox(height: 18),
          Text(tx('Account on hold'), style: T.h1, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Text(
            '${s.name} ${tx('is on hold, so buyers cannot see your listings right now. Please contact Khoj support to sort it out.')}',
            style: T.body,
            textAlign: TextAlign.center,
          ),
          const Spacer(),
          KButton(label: context.tr('logOut'), style: KButtonStyle.outline, onPressed: () => confirmLogout(context)),
        ]),
      );
}

// ------------------------------------------------------------------ pieces
enum _Dot { done, active, todo }

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.state, required this.title, required this.sub, this.last = false});
  final _Dot state;
  final String title;
  final String sub;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (state) {
      _Dot.done => (K.green, K.white, Icons.check),
      _Dot.active => (K.ochre, K.white, Icons.more_horiz),
      _Dot.todo => (K.chipBg, K.muted2, Icons.verified_outlined),
    };
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: fg),
          ),
          if (!last) Expanded(child: Container(width: 2, color: state == _Dot.done ? K.green : K.line2)),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 16, top: 2),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: state == _Dot.todo ? K.muted : K.ink)),
              Text(sub, style: T.small),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.sub});
  final IconData icon;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Icon(icon, color: K.crimson, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
          Flexible(child: Text(sub, style: T.small, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis)),
        ]),
      );
}

/// Skips Saturdays (Nepal's weekly holiday).
DateTime _addWorkingDays(DateTime from, int days) {
  var d = from;
  var left = days;
  while (left > 0) {
    d = d.add(const Duration(days: 1));
    if (d.weekday != DateTime.saturday) left--;
  }
  return d;
}
