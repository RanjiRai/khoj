import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/tx.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/extras_widgets.dart';
import 'documents.dart';
import 'supplier_shell.dart';
import '../../widgets/supplier_media.dart';

/// Supplier home: verification status, numbers at a glance, new enquiries, hidden listings.
class SupplierDashboardScreen extends StatelessWidget {
  const SupplierDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sid = mySupplierId(context);
    return Scaffold(
      backgroundColor: K.cream,
      body: SafeArea(
        child: StreamBuilder<Supplier?>(
          stream: Db.instance.supplier(sid),
          builder: (context, supSnap) {
            if (supSnap.hasError) {
              return MessageView(icon: Icons.cloud_off, title: tx('Could not load'), message: firestoreError(supSnap.error));
            }
            if (!supSnap.hasData) return const LoadingView();
            final s = supSnap.data;
            if (s == null) {
              return MessageView(
                icon: Icons.storefront_outlined,
                title: tx('Business profile not found'),
                message: tx('We could not find the business linked to this login. Contact Khoj support.'),
              );
            }
            return StreamBuilder<List<Listing>>(
              stream: Db.instance.supplierListings(sid),
              builder: (context, lSnap) => StreamBuilder<List<Enquiry>>(
                stream: Db.instance.supplierEnquiries(sid),
                builder: (context, eSnap) {
                  final err = lSnap.error ?? eSnap.error;
                  if (err != null) {
                    return MessageView(icon: Icons.cloud_off, title: tx('Could not load'), message: firestoreError(err));
                  }
                  return _Body(
                    supplier: s,
                    listings: lSnap.data,
                    enquiries: eSnap.data,
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.supplier, required this.listings, required this.enquiries});
  final Supplier supplier;
  final List<Listing>? listings;
  final List<Enquiry>? enquiries;

  @override
  Widget build(BuildContext context) {
    final s = supplier;
    final all = listings ?? const <Listing>[];
    final live = all.where((l) => l.isLive).length;
    final out = all.where((l) => l.isLive && l.stock == Stock.out).length;
    final hidden = all.where((l) => l.hidden).toList();
    final fresh = (enquiries ?? const <Enquiry>[]).where((e) => e.status == EnquiryStatus.sent).toList();
    final loading = listings == null || enquiries == null;

    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
      // ---------- header
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tx('SUPPLIER PORTAL'), style: T.label.copyWith(color: K.crimson)),
            const SizedBox(height: 2),
            Text('Namaste, ${s.name}', style: T.h1.copyWith(fontSize: 26)),
            if (s.place.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(children: [
                  Icon(Icons.location_on_outlined, size: 16, color: K.muted),
                  const SizedBox(width: 3),
                  Flexible(child: Text(s.place, style: T.small.copyWith(fontSize: 14))),
                ]),
              ),
          ]),
        ),
        const SizedBox(width: 4),
        const NotificationBell(),
        const SizedBox(width: 4),
        SupplierLogo(s, size: 52),
      ]),
      const SizedBox(height: 16),

      // ---------- verification
      _VerificationCard(s),
      const SizedBox(height: 16),

      // ---------- numbers
      Row(children: [
        _Stat(value: loading ? '–' : '$live', label: tx('Published\nlistings'), color: K.ink, onTap: () => context.go('/sp/listings')),
        const SizedBox(width: 10),
        _Stat(
          value: loading ? '–' : '${fresh.length}',
          label: fresh.length == 1 ? 'New\nenquiry' : 'New\nenquiries',
          color: fresh.isEmpty ? K.ink : K.crimson,
          onTap: () => context.go('/sp/enquiries'),
        ),
        const SizedBox(width: 10),
        _Stat(
          value: loading ? '–' : '$out',
          label: tx('Out of\nstock'),
          color: out == 0 ? K.ink : K.ochreText,
          onTap: () => context.go('/sp/listings'),
        ),
      ]),
      const SizedBox(height: 14),

      // ---------- quick actions
      Row(children: [
        Expanded(
          child: KButton(label: tx('Add listing'), icon: Icons.add, height: 48, onPressed: () => context.push('/sp/listing/new')),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: KButton(
            label: tx('All enquiries'),
            icon: Icons.chat_bubble_outline,
            height: 48,
            style: KButtonStyle.outline,
            onPressed: () => context.go('/sp/enquiries'),
          ),
        ),
      ]),

      // ---------- hidden by admin
      if (hidden.isNotEmpty) ...[
        const SizedBox(height: 16),
        _HiddenCard(hidden),
      ],

      // ---------- new enquiries
      SectionHeader(tx('New enquiries'),
          action: tx('See all'), onAction: () => context.go('/sp/enquiries'), padding: const EdgeInsets.fromLTRB(0, 22, 0, 10)),
      if (loading)
        const LoadingView()
      else if (fresh.isEmpty)
        KCard(
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: K.chipBg, borderRadius: K.r12),
              child: Icon(Icons.inbox_outlined, color: K.muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tx('No new enquiries'), style: T.h3),
                Text(tx('When a buyer asks about your materials, it shows up here.'), style: T.small),
              ]),
            ),
          ]),
        )
      else
        for (final e in fresh.take(3)) _EnquiryRow(e),
    ]);
  }
}

// ------------------------------------------------------------------ verification card
class _VerificationCard extends StatelessWidget {
  const _VerificationCard(this.s);
  final Supplier s;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon, title, sub) = switch (s.verification) {
      'verified' => (K.greenSoft, K.green, Icons.verified, tx('Verified by Khoj'), tx('Buyers see a Verified badge on your listings.')),
      'suspended' => (
          K.errorSoft,
          K.error,
          Icons.block,
          tx('Account on hold'),
          tx('Buyers cannot see your listings. Contact Khoj support.')
        ),
      _ => (
          K.ochreSoft,
          K.ochreText,
          Icons.hourglass_top_rounded,
          tx('Verification pending'),
          tx('Khoj admin is checking your details. Buyers see “Verification pending” on your listings.')
        ),
    };
    final pending = s.verification == 'pending';
    final needDocs = pending && !hasRequiredDocs(s);
    return Material(
      color: bg,
      borderRadius: K.r16,
      child: InkWell(
        borderRadius: K.r16,
        onTap: () => context.push(needDocs ? '/sp/documents' : '/sp/verification'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: fg, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fg)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(fontSize: 13, height: 1.35, color: fg)),
                if (pending) ...[
                  const SizedBox(height: 6),
                  Text(needDocs ? tx('Upload your documents ›') : tx('View status ›'),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: fg)),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ stat tile
class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color, this.onTap});
  final String value;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: KCard(
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(fontSize: 26, height: 1.1, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 4),
            Text(label, style: T.small.copyWith(height: 1.25, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

// ------------------------------------------------------------------ hidden listings
class _HiddenCard extends StatelessWidget {
  const _HiddenCard(this.hidden);
  final List<Listing> hidden;

  @override
  Widget build(BuildContext context) {
    final first = hidden.first;
    final reason = (first.hiddenReason ?? '').trim();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: K.errorSoft, borderRadius: K.r16, border: Border.all(color: const Color(0xFFF5C9C4))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.visibility_off_outlined, color: K.error, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(hidden.length == 1 ? '1 listing hidden' : '${hidden.length} listings hidden',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: K.error)),
            const SizedBox(height: 2),
            Text(
              '“${first.name}” ${tx('was hidden by Khoj admin')}${reason.isEmpty ? '' : ': $reason'}. ' +
              tx('Update it to request a review.'),
              style: TextStyle(fontSize: 13, height: 1.35, color: K.error),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ enquiry row
class _EnquiryRow extends StatelessWidget {
  const _EnquiryRow(this.e);
  final Enquiry e;

  @override
  Widget build(BuildContext context) {
    final qty = e.quantity == e.quantity.roundToDouble() ? e.quantity.toInt().toString() : e.quantity.toString();
    return KCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => context.push('/sp/enquiry/${e.id}'),
      child: Row(children: [
        SupplierAvatar(_initials(e.buyerName), size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(e.buyerName.isEmpty ? tx('Buyer') : e.buyerName, style: T.h3, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 6),
              Pill(tx('NEW')),
            ]),
            const SizedBox(height: 2),
            Text('${e.listingName} · ${npr0(qty)} ${e.unit}',
                style: T.small.copyWith(fontSize: 13.5), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(timeAgo(e.createdAt), style: T.tiny),
          ]),
        ),
        Icon(Icons.chevron_right, color: K.muted2),
      ]),
    );
  }
}

String _initials(String name) {
  final w = name.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (w.isEmpty) return 'B';
  if (w.length == 1) return w.first[0].toUpperCase();
  return (w[0][0] + w[1][0]).toUpperCase();
}

/// "2000" -> "2,000"
String npr0(String digits) {
  final n = int.tryParse(digits);
  if (n == null) return digits;
  return npr(n).replaceFirst('NPR ', '');
}
