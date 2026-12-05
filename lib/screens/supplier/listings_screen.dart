import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/tx.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_image.dart';
import 'supplier_shell.dart';

enum _Filter { all, published, out, unpublished, hidden }

/// Supplier's own listings — published, drafts and hidden ones.
class SupplierListingsScreen extends StatefulWidget {
  const SupplierListingsScreen({super.key});

  @override
  State<SupplierListingsScreen> createState() => _SupplierListingsScreenState();
}

class _SupplierListingsScreenState extends State<SupplierListingsScreen> {
  _Filter _filter = _Filter.all;

  bool _match(Listing l, _Filter f) => switch (f) {
        _Filter.all => true,
        _Filter.published => l.isLive,
        _Filter.out => l.stock == Stock.out,
        _Filter.unpublished => !l.published && !l.hidden,
        _Filter.hidden => l.hidden,
      };

  @override
  Widget build(BuildContext context) {
    final sid = mySupplierId(context);
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('My listings'), subtitle: tx('Only your business’s listings are shown'), showBack: false),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/sp/listing/new'),
        backgroundColor: K.crimson,
        foregroundColor: K.white,
        icon: const Icon(Icons.add),
        label: Text(tx('Add listing'), style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: StreamBuilder<List<Listing>>(
        stream: Db.instance.supplierListings(sid),
        builder: (context, snap) {
          if (snap.hasError) {
            return MessageView(icon: Icons.cloud_off, title: tx('Could not load'), message: firestoreError(snap.error));
          }
          final all = snap.data;
          if (all == null) return const LoadingView();
          if (all.isEmpty) {
            return MessageView(
              icon: Icons.inventory_2_outlined,
              title: tx('No listings yet'),
              message: tx('Add the materials you sell — with price and stock — so buyers can find you.'),
              action: tx('Add your first listing'),
              onAction: () => context.push('/sp/listing/new'),
            );
          }
          final shown = all.where((l) => _match(l, _filter)).toList();
          int count(_Filter f) => all.where((l) => _match(l, f)).length;

          return Column(children: [
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                children: [
                  for (final (f, label) in [
                    (_Filter.all, tx('All')),
                    (_Filter.published, tx('Published')),
                    (_Filter.out, tx('Out of stock')),
                    (_Filter.unpublished, tx('Unpublished')),
                    (_Filter.hidden, tx('Hidden')),
                  ])
                    if (f == _Filter.all || count(f) > 0)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('$label · ${count(f)}'),
                          selected: _filter == f,
                          showCheckmark: false,
                          selectedColor: K.inkBg,
                          backgroundColor: K.surface,
                          side: BorderSide(color: _filter == f ? K.inkBg : K.line2),
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _filter == f ? K.white : K.ink,
                          ),
                          onSelected: (_) => setState(() => _filter = f),
                        ),
                      ),
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? MessageView(icon: Icons.filter_alt_off_outlined, title: tx('Nothing here'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                      itemCount: shown.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _Row(shown[i]),
                    ),
            ),
          ]);
        },
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.l);
  final Listing l;

  Future<void> _quick(BuildContext context, String action) async {
    try {
      switch (action) {
        case 'in':
          await Db.instance.setListingStock(l.id, Stock.inStock);
        case 'low':
          await Db.instance.setListingStock(l.id, Stock.low);
        case 'out':
          await Db.instance.setListingStock(l.id, Stock.out);
        case 'publish':
          await Db.instance.setListingPublished(l.id, true);
        case 'unpublish':
          await Db.instance.setListingPublished(l.id, false);
      }
      if (context.mounted) context.toast(tx('Saved'));
    } catch (e) {
      if (context.mounted) context.toast(firestoreError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (statusText, statusBg, statusFg) = l.hidden
        ? (tx('Hidden by admin'), K.errorSoft, K.error)
        : !l.published
            ? (tx('Unpublished'), K.chipBg, K.muted)
            : (tx('Published'), K.greenSoft, K.green);

    return KCard(
      padding: const EdgeInsets.all(10),
      onTap: () => context.push('/sp/listing/${l.id}'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ListingImage(l, width: 72, height: 72, radius: 12),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              l.grade.isEmpty ? l.name : '${l.name} · ${l.grade}',
              style: T.h3.copyWith(fontSize: 15),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            PriceLabel(l, size: 14),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Pill(statusText, bg: statusBg, fg: statusFg),
              StockLabel(l.stock),
              Text(updatedLabel(l.updatedAt), style: T.tiny),
            ]),
          ]),
        ),
        PopupMenuButton<String>(
          tooltip: tx('Quick change'),
          icon: Icon(Icons.more_vert, color: K.muted),
          onSelected: (a) => _quick(context, a),
          itemBuilder: (_) => [
            if (l.stock != Stock.inStock) PopupMenuItem(value: 'in', child: Text(tx('Mark in stock'))),
            if (l.stock != Stock.low) PopupMenuItem(value: 'low', child: Text(tx('Mark low stock'))),
            if (l.stock != Stock.out) PopupMenuItem(value: 'out', child: Text(tx('Mark out of stock'))),
            if (!l.hidden && !l.published) PopupMenuItem(value: 'publish', child: Text(tx('Publish'))),
            if (!l.hidden && l.published) PopupMenuItem(value: 'unpublish', child: Text(tx('Unpublish'))),
          ],
        ),
      ]),
    );
  }
}
