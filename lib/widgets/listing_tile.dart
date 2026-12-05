import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/geo.dart';
import '../core/theme.dart';
import '../models/models.dart';
import 'common.dart';
import 'listing_image.dart';

/// A material listing row: photo, name, supplier + distance, price, stock.
class ListingTile extends StatelessWidget {
  const ListingTile(this.listing, {super.key, this.showSupplier = true, this.onTap});
  final Listing listing;
  final bool showSupplier;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final place = context.watch<AppState>().place;
    final km = listing.distanceFrom(place?.point);
    return KCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.all(10),
      onTap: onTap ?? () => context.push('/listing/${listing.id}'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ListingImage(listing, width: 76, height: 76, radius: 14),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(listing.name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            if (showSupplier)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Row(children: [
                  Flexible(
                    child: Text(
                      listing.supplierName + (km != null ? ' · ${formatKm(km)}' : ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.small,
                    ),
                  ),
                  if (listing.supplierVerified) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.verified, size: 14, color: K.green),
                  ],
                ]),
              )
            else if (listing.grade.isNotEmpty)
              Text(listing.grade, style: T.small),
            const SizedBox(height: 4),
            PriceLabel(listing, size: 15),
            const SizedBox(height: 2),
            StockLabel(listing.stock, updated: listing.updatedAt),
          ]),
        ),
      ]),
    );
  }
}
