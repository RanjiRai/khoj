import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../core/tx.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_image.dart';

/// Materials the buyer opened recently (kept on this phone).
class RecentlyViewedScreen extends StatelessWidget {
  const RecentlyViewedScreen({super.key});

  Future<void> _clear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tx('Clear viewing history?')),
        content: Text(tx('Materials you viewed are removed from this list on this phone. Saved items are not affected.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tx('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(tx('Clear'), style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppState>().clearRecentViews();
      if (context.mounted) context.toast(tx('History cleared'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = app.recentViews;
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(
        title: tx('Recently viewed'),
        subtitle: items.isEmpty ? null : '${items.length} ${tx('materials')}',
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () => _clear(context),
              child: Text(tx('Clear'), style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800)),
            ),
        ],
      ),
      body: items.isEmpty
          ? MessageView(
              icon: Icons.history,
              title: tx('Nothing viewed yet'),
              message: tx('Materials you open appear here so you can find them again quickly.'),
              action: tx('Find materials'),
              onAction: () => context.go('/home'),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              for (final (id, at) in items) _RecentTile(listingId: id, viewedAt: at),
            ]),
    );
  }
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.listingId, required this.viewedAt});
  final String listingId;
  final DateTime viewedAt;

  @override
  Widget build(BuildContext context) => StreamBuilder<Listing?>(
        stream: Db.instance.listing(listingId),
        builder: (context, snap) {
          final l = snap.data;
          if (l == null) {
            if (snap.connectionState == ConnectionState.waiting) {
              return Container(
                height: 84,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: K.surface, borderRadius: K.r18, border: Border.all(color: K.line)),
              );
            }
            // Removed or hidden listing: quietly drop it from the history.
            WidgetsBinding.instance.addPostFrameCallback((_) => context.read<AppState>().removeRecentView(listingId));
            return const SizedBox.shrink();
          }
          if (!l.isLive) return const SizedBox.shrink();
          return KCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            onTap: () => context.push('/listing/${l.id}'),
            child: Row(children: [
              ListingImage(l, width: 64, height: 64, radius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: K.ink)),
                  Text(l.supplierName, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.small),
                  const SizedBox(height: 2),
                  Text(priceText(l), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: K.crimson)),
                ]),
              ),
              Text(timeAgo(viewedAt), style: T.tiny),
            ]),
          );
        },
      );
}
