import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_state.dart';
import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/extras_widgets.dart';
import '../../widgets/listing_image.dart';

/// Opens the phone dialer with the supplier's business phone.
Future<void> callSupplier(BuildContext context, String name, String phone) async {
  final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.isEmpty) {
    context.toast(context.trNow('noPhone'), error: true);
    return;
  }
  // Landlines like 01-4350112 are dialled as +977 1 4350112; mobiles as +977 98…
  final intl = digits.startsWith('+')
      ? digits
      : digits.startsWith('0')
          ? '+977${digits.substring(1)}'
          : '+977$digits';
  final ok = await launchUrl(Uri(scheme: 'tel', path: intl));
  if (!ok && context.mounted) context.toast('${context.trNow('callManually')} $phone ($name)');
}

class ListingScreen extends StatelessWidget {
  const ListingScreen({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Listing?>(
      stream: Db.instance.listing(listingId),
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: const KAppBar(title: ''),
            body: MessageView(
              icon: Icons.visibility_off_outlined,
              title: context.tr('listingUnavailable'),
              message: context.tr('listingUnavailableSub'),
            ),
          );
        }
        final l = snap.data;
        if (l == null) {
          return Scaffold(
            appBar: const KAppBar(title: ''),
            body: snap.connectionState == ConnectionState.waiting
                ? const LoadingView()
                : MessageView(icon: Icons.inventory_2_outlined, title: context.tr('listingUnavailable')),
          );
        }
        // Remember it for "Recently viewed" (buyers only, live listings only).
        if (l.isLive) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) context.read<AppState>().addRecentView(l.id);
          });
        }
        return _ListingView(l);
      },
    );
  }
}

class _ListingView extends StatelessWidget {
  const _ListingView(this.l);
  final Listing l;

  @override
  Widget build(BuildContext context) {
    final here = context.watch<AppState>().place?.point;
    final km = l.distanceFrom(here);
    return Scaffold(
      backgroundColor: K.cream,
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 280,
          backgroundColor: K.inkBg,
          leading: const KBackButton(color: K.white),
          actions: [
            Padding(padding: const EdgeInsets.only(right: 8), child: SaveButton(type: 'listing', refId: l.id, onDark: true)),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(fit: StackFit.expand, children: [
              ListingGallery(l),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x662A1E17), Color(0x002A1E17), Color(0x002A1E17)],
                    stops: [0, 0.35, 1],
                  ),
                ),
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (l.grade.isNotEmpty) Pill(l.grade, bg: K.chipBg, fg: K.ink),
                VerifiedPill(verified: l.supplierVerified),
              ]),
              const SizedBox(height: 8),
              Text(l.name, style: T.h1.copyWith(fontSize: 26)),
              const SizedBox(height: 6),
              PriceLabel(l, size: 22),
              if (!l.priceOnRequest)
                Text(context.tr('priceIndicative'), style: T.tiny),
              const SizedBox(height: 6),
              StockLabel(l.stock, updated: l.updatedAt),
              if (l.minOrder.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('${context.tr('minOrder')}: ${l.minOrder}', style: T.small),
              ],
              if (l.stock == Stock.out) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: K.errorSoft, borderRadius: K.r14),
                  child: Text(context.tr('outOfStockNote'), style: TextStyle(color: K.error, fontWeight: FontWeight.w600)),
                ),
              ],
              const SizedBox(height: 16),
              // supplier card
              KCard(
                padding: const EdgeInsets.all(12),
                onTap: () => context.push('/supplier/${l.supplierId}'),
                child: Row(children: [
                  SupplierAvatar(l.supplierInitials, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.supplierName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      Text('${l.supplierPlace}${km != null ? ' · ${formatKm(km)}' : ''}', style: T.small),
                    ]),
                  ),
                  Text(context.tr('profile'),
                      style: TextStyle(color: K.crimson, fontWeight: FontWeight.w700, fontSize: 14)),
                ]),
              ),
              const SizedBox(height: 10),
              _OtherSuppliers(l),
              if (l.description.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(context.tr('aboutMaterial'), style: T.h3),
                const SizedBox(height: 4),
                Text(l.description, style: T.body),
              ],
              if (l.specs.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(context.tr('specifications'), style: T.h3),
                const SizedBox(height: 8),
                KCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Column(children: [
                    for (final e in l.specs.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(children: [
                          Expanded(child: Text(e.key, style: T.small)),
                          Text(e.value, style: const TextStyle(fontWeight: FontWeight.w700)),
                        ]),
                      ),
                  ]),
                ),
              ],
              const SizedBox(height: 110),
            ]),
          ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(color: K.surface, border: Border(top: BorderSide(color: K.line))),
          child: Row(children: [
            KButton(
              label: context.tr('call'),
              icon: Icons.call_outlined,
              style: KButtonStyle.outline,
              expand: false,
              onPressed: () => callSupplier(context, l.supplierName, l.supplierPhone),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: KButton(
                label: l.stock == Stock.out
                    ? context.tr('askWhenBack')
                    : l.priceOnRequest
                        ? context.tr('requestQuote')
                        : context.tr('sendEnquiry'),
                icon: Icons.send_outlined,
                onPressed: () => context.push('/enquire/${l.id}'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _OtherSuppliers extends StatelessWidget {
  const _OtherSuppliers(this.l);
  final Listing l;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Listing>>(
        stream: Db.instance.listingsByMaterial(l.materialKey),
        builder: (context, snap) {
          final others = (snap.data ?? const <Listing>[]).where((x) => x.id != l.id).toList();
          if (others.isEmpty) return const SizedBox();
          final prices = others.where((x) => x.price != null).map((x) => x.price!).toList()..sort();
          return GestureDetector(
            onTap: () => context.push('/material/${l.materialKey}'),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(color: K.ochreSoft, borderRadius: K.r14),
              child: Row(children: [
                Icon(Icons.storefront_outlined, color: K.ochreText, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${context.tr('alsoAt')} ${others.length} ${context.tr('otherSuppliers')}'
                    '${prices.isEmpty ? '' : ' · ${context.tr('from')} ${npr(prices.first)}/${l.unit}'}',
                    style: TextStyle(color: K.ochreText, fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
                Text('${context.tr('seeAll')} →',
                    style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800, fontSize: 14)),
              ]),
            ),
          );
        },
      );
}
