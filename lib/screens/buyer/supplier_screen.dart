import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/extras_widgets.dart';
import '../../widgets/reviews.dart';
import '../../widgets/listing_image.dart';
import '../../widgets/listing_tile.dart';
import 'listing_screen.dart' show callSupplier;
import '../../widgets/supplier_media.dart';

class SupplierScreen extends StatelessWidget {
  const SupplierScreen({super.key, required this.supplierId});
  final String supplierId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Supplier?>(
      stream: Db.instance.supplier(supplierId),
      builder: (context, snap) {
        final s = snap.data;
        if (snap.hasError) {
          return Scaffold(appBar: const KAppBar(title: ''), body: MessageView(icon: Icons.error_outline, title: firestoreError(snap.error)));
        }
        if (s == null) {
          return Scaffold(
            appBar: const KAppBar(title: ''),
            body: snap.connectionState == ConnectionState.waiting
                ? const LoadingView()
                : MessageView(icon: Icons.storefront_outlined, title: context.tr('supplierNotFound')),
          );
        }
        return _SupplierView(s);
      },
    );
  }
}

class _SupplierView extends StatelessWidget {
  const _SupplierView(this.s);
  final Supplier s;

  void _chooseMaterial(BuildContext context, List<Listing> listings) {
    if (listings.isEmpty) {
      context.toast(context.trNow('noMaterialsToEnquire'));
      return;
    }
    if (listings.length == 1) {
      context.push('/enquire/${listings.first.id}');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: K.cream,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 16, 16, 16), children: [
          Text(context.trNow('whichMaterial'), style: T.h2),
          const SizedBox(height: 10),
          for (final l in listings)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: ListingImage(l, width: 44, height: 44, radius: 10),
              title: Text(l.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(priceText(l), style: T.small),
              onTap: () {
                Navigator.of(sheet).pop();
                context.push('/enquire/${l.id}');
              },
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final here = context.watch<AppState>().place?.point;
    final km = (here == null || s.geo == null) ? null : distanceKm(here, s.geo!);
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: K.cream,
      body: StreamBuilder<List<Listing>>(
        stream: Db.instance.listingsBySupplier(s.id),
        builder: (context, snap) {
          final listings = snap.data ?? const <Listing>[];
          return ListView(padding: EdgeInsets.zero, children: [
            // cover (the supplier's own photo, or the sample picture)
            SupplierCover(s, builder: (coverImage) => Container(
              padding: EdgeInsets.fromLTRB(16, top + 4, 16, 18),
              decoration: BoxDecoration(
                color: K.inkBg,
                image: coverImage == null
                    ? null
                    : DecorationImage(
                        image: coverImage,
                        fit: BoxFit.cover,
                        colorFilter: ColorFilter.mode(const Color(0xFF2A1E17).withValues(alpha: 0.62), BlendMode.srcATop),
                      ),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const KBackButton(color: K.white),
                  const Spacer(),
                  SaveButton(type: 'supplier', refId: s.id, onDark: true),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Container(
                    decoration: BoxDecoration(color: K.surface, borderRadius: BorderRadius.circular(20)),
                    padding: const EdgeInsets.all(3),
                    child: SupplierLogo(s, size: 60),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: K.white)),
                      Text('${s.type.isEmpty ? '' : '${s.type} · '}${s.place}',
                          style: const TextStyle(fontSize: 14, color: Color(0xFFD9CBBE))),
                      const SizedBox(height: 4),
                      VerifiedPill(verified: s.isVerified),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.only(top: 12),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFF47362C)))),
                  child: Row(children: [
                    _stat(s.reviews == 0 ? context.tr('ratingNew') : '★ ${s.rating.toStringAsFixed(1)}',
                        s.reviews == 0 ? context.tr('noReviewsYet') : '${s.reviews} ${context.tr('reviews')}'),
                    _stat(s.replyTime, context.tr('replyTime')),
                    _stat('${listings.length}', context.tr('materialsCount')),
                    _stat(km == null ? '${DateTime.now().year - s.since}y' : formatKm(km),
                        km == null ? context.tr('onKhoj') : context.tr('away')),
                  ]),
                ),
              ]),
            )),
            if (!s.isVerified)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: K.ochreSoft, borderRadius: K.r14),
                child: Row(children: [
                  Icon(Icons.schedule, color: K.ochreText, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.tr('pendingNote'), style: TextStyle(color: K.ochreText, fontSize: 13))),
                ]),
              ),
            // actions
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                Expanded(
                  child: Material(
                    color: K.surface,
                    shape: RoundedRectangleBorder(borderRadius: K.r16, side: BorderSide(color: K.ink, width: 1.5)),
                    child: InkWell(
                      borderRadius: K.r16,
                      onTap: () => callSupplier(context, s.name, s.businessPhone),
                      child: SizedBox(
                        height: 52,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.call_outlined, size: 19),
                          const SizedBox(width: 8),
                          Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(context.tr('businessPhone'), style: TextStyle(fontSize: 11, color: K.muted, height: 1.1)),
                            Text(s.businessPhone.isEmpty ? '—' : s.businessPhone,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.2)),
                          ]),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: KButton(
                    label: context.tr('sendEnquiry'),
                    height: 52,
                    onPressed: () => _chooseMaterial(context, listings),
                  ),
                ),
              ]),
            ),
            SectionHeader('${context.tr('materials')} (${listings.length})'),
            if (snap.connectionState == ConnectionState.waiting && snap.data == null) const LoadingView(),
            if (snap.data != null && listings.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(context.tr('noListingsYet'), style: T.body),
              ),
            for (final l in listings) ListingTile(l, showSupplier: false),
            SectionHeader(context.tr('reviewsTitle')),
            ReviewsSection(supplier: s),
            SectionHeader(context.tr('about')),
            KCard(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (s.about.isNotEmpty) ...[Text(s.about, style: T.body), const SizedBox(height: 10)],
                _info(Icons.person_outline, context.tr('contactPerson'), s.contactPerson),
                _info(Icons.call_outlined, context.tr('businessPhone'), s.businessPhone),
                _info(Icons.mail_outline, context.tr('email'), s.email),
                _info(Icons.location_on_outlined, context.tr('location'), s.place),
                _info(Icons.calendar_today_outlined, context.tr('sellingSince'), '${s.since}'),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  Widget _stat(String value, String label) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: K.white)),
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFFD9CBBE))),
        ]),
      );

  Widget _info(IconData icon, String label, String value) => value.isEmpty
      ? const SizedBox()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Icon(icon, size: 18, color: K.muted),
            const SizedBox(width: 10),
            SizedBox(width: 110, child: Text(label, style: T.small)),
            Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        );
}
