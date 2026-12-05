import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_image.dart';

/// Every supplier selling one material (same materialKey), so buyers can choose.
class MaterialSuppliersScreen extends StatefulWidget {
  const MaterialSuppliersScreen({super.key, required this.materialKey});
  final String materialKey;

  @override
  State<MaterialSuppliersScreen> createState() => _MaterialSuppliersScreenState();
}

enum _Sort { nearest, cheapest, newest }

class _MaterialSuppliersScreenState extends State<MaterialSuppliersScreen> {
  _Sort _sort = _Sort.nearest;
  bool _verifiedOnly = false;
  bool _inStock = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final here = app.place?.point;
    return StreamBuilder<List<Listing>>(
      stream: Db.instance.listingsByMaterial(widget.materialKey),
      builder: (context, snap) {
        final all = snap.data;
        final first = (all == null || all.isEmpty) ? null : all.first;
        Widget body;
        if (snap.hasError) {
          body = MessageView(icon: Icons.error_outline, title: firestoreError(snap.error));
        } else if (all == null) {
          body = const LoadingView();
        } else if (all.isEmpty) {
          body = MessageView(icon: Icons.storefront_outlined, title: context.tr('noSuppliersYet'));
        } else {
          final list = all.where((l) => (!_verifiedOnly || l.supplierVerified) && (!_inStock || l.stock != Stock.out)).toList();
          switch (_sort) {
            case _Sort.nearest:
              list.sort((a, b) => (a.distanceFrom(here) ?? 1e9).compareTo(b.distanceFrom(here) ?? 1e9));
            case _Sort.cheapest:
              list.sort((a, b) => (a.price ?? 1e12).compareTo(b.price ?? 1e12));
            case _Sort.newest:
              list.sort((a, b) => (b.updatedAt ?? DateTime(2000)).compareTo(a.updatedAt ?? DateTime(2000)));
          }
          final f0 = all.first;
          final prices = all.where((x) => x.price != null).expand((x) => [x.price!, x.priceMax ?? x.price!]).toList()..sort();
          body = ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            // material summary
            KCard(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                ListingImage(f0, width: 58, height: 58, radius: 14),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (f0.grade.isNotEmpty) Text(f0.grade, style: T.tiny),
                    Text(
                      prices.isEmpty
                          ? context.tr('requestQuote')
                          : 'NPR ${prices.first.round()} – ${prices.last.round()} /${f0.unit}',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    Text('${all.length} ${context.tr('suppliersCount')} · ${context.tr('indicativePrices')}', style: T.tiny),
                  ]),
                ),
              ]),
            ),
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 10, 16, 4), children: [
                _chip(context.tr('nearest'), _sort == _Sort.nearest, () => setState(() => _sort = _Sort.nearest)),
                _chip(context.tr('cheapest'), _sort == _Sort.cheapest, () => setState(() => _sort = _Sort.cheapest)),
                _chip(context.tr('newest'), _sort == _Sort.newest, () => setState(() => _sort = _Sort.newest)),
                Container(width: 1, margin: const EdgeInsets.fromLTRB(2, 6, 10, 6), color: K.line2),
                _chip(context.tr('verifiedOnly'), _verifiedOnly, () => setState(() => _verifiedOnly = !_verifiedOnly)),
                _chip(context.tr('inStock'), _inStock, () => setState(() => _inStock = !_inStock)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Text('${context.tr('showing')} ${list.length} · ${app.placeLabel()}', style: T.small),
            ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(30),
                child: Text(context.tr('noMatchFilters'), textAlign: TextAlign.center, style: T.body),
              ),
            for (final l in list) _SupplierRow(l, km: l.distanceFrom(here)),
          ]);
        }
        return Scaffold(
          backgroundColor: K.cream,
          appBar: KAppBar(title: first?.name ?? context.tr('suppliers'), subtitle: context.tr('suppliersForMaterial')),
          body: body,
        );
      },
    );
  }

  Widget _chip(String label, bool on, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? K.inkBg : K.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: on ? K.inkBg : K.line2, width: 1.5),
            ),
            child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: on ? K.white : K.ink)),
          ),
        ),
      );
}

class _SupplierRow extends StatelessWidget {
  const _SupplierRow(this.l, {this.km});
  final Listing l;
  final double? km;

  @override
  Widget build(BuildContext context) => KCard(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.all(12),
        onTap: () => context.push('/listing/${l.id}'),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SupplierAvatar(l.supplierInitials, size: 52),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(l.supplierName,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 6),
                VerifiedPill(verified: l.supplierVerified),
              ]),
              Text('${l.supplierPlace}${km != null ? ' · ${formatKm(km!)}' : ''}', style: T.tiny),
              const SizedBox(height: 4),
              Row(children: [
                PriceLabel(l, size: 15),
                const SizedBox(width: 8),
                Flexible(child: StockLabel(l.stock)),
              ]),
              if (l.minOrder.isNotEmpty) Text('${context.tr('minOrder')} ${l.minOrder}', style: T.tiny),
            ]),
          ),
          Padding(padding: EdgeInsets.only(top: 14), child: Icon(Icons.chevron_right, color: K.muted2)),
        ]),
      );
}
