import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/tx.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_tile.dart';

/// Shown after a new listing is published: "Your listing is live" + how buyers see it.
class ListingPublishedScreen extends StatelessWidget {
  const ListingPublishedScreen({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.cream,
      body: SafeArea(
        child: StreamBuilder<Listing?>(
          stream: Db.instance.listing(listingId),
          builder: (context, snap) {
            final l = snap.data;
            return ListView(padding: const EdgeInsets.fromLTRB(24, 32, 24, 24), children: [
              Center(
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(color: K.greenSoft, shape: BoxShape.circle),
                  child: Icon(Icons.check_rounded, color: K.green, size: 46),
                ),
              ),
              const SizedBox(height: 16),
              Text(tx('Your listing is live'), style: T.h1, textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(
                tx('Buyers can now find it in search, in its category and on your supplier profile.'),
                style: T.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Text(tx('HOW BUYERS SEE IT'), style: T.label),
              const SizedBox(height: 8),
              if (l == null)
                const LoadingView()
              else
                IgnorePointer(child: ListingTile(l, onTap: () {})),
              const SizedBox(height: 28),
              KButton(
                label: tx('Add another listing'),
                icon: Icons.add,
                onPressed: () => context.pushReplacement('/sp/listing/new'),
              ),
              const SizedBox(height: 10),
              KButton(
                label: tx('Back to my listings'),
                style: KButtonStyle.outline,
                onPressed: () => context.canPop() ? context.pop() : context.go('/sp/listings'),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
