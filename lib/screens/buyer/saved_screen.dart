import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../services/extras_db.dart';
import '../../widgets/common.dart';
import '../../widgets/extras_widgets.dart';
import '../../widgets/listing_tile.dart';
import '../../widgets/supplier_media.dart';

/// Buyer "Saved" tab: saved materials and saved suppliers.
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: K.cream,
          appBar: KAppBar(title: context.tr('savedTitle'), showBack: false),
          body: Column(children: [
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: K.chipBg, borderRadius: K.r14),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(color: K.surface, borderRadius: K.r12, boxShadow: K.shadow(0.06)),
                labelColor: K.ink,
                unselectedLabelColor: K.muted,
                labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                tabs: [Tab(text: context.tr('savedTabMaterials')), Tab(text: context.tr('savedTabSuppliers'))],
              ),
            ),
            const Expanded(child: TabBarView(children: [_SavedMaterials(), _SavedSuppliers()])),
          ]),
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty(this.titleKey);
  final String titleKey;

  @override
  Widget build(BuildContext context) => MessageView(
        icon: Icons.favorite_border,
        title: context.tr(titleKey),
        message: context.tr('savedEmptySub'),
        action: context.tr('findMaterials'),
        onAction: () => context.go('/home'),
      );
}

/// Swipe left to remove.
Widget _removable(BuildContext context, String type, String refId, Widget child) => Dismissible(
      key: ValueKey('$type-$refId'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(color: K.errorSoft, borderRadius: K.r16),
        child: Text(context.tr('remove'), style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
      ),
      onDismissed: (_) {
        ExtrasDb.instance.setSaved(type, refId, false);
        context.toast(context.trNow('savedRemoved'));
      },
      child: child,
    );

class _SavedMaterials extends StatelessWidget {
  const _SavedMaterials();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SavedItem>>(
        stream: ExtrasDb.instance.savedItems('listing'),
        builder: (context, snap) {
          if (snap.hasError) return MessageView(icon: Icons.cloud_off, title: firestoreError(snap.error));
          if (!snap.hasData) return const LoadingView();
          final items = snap.data!;
          if (items.isEmpty) return const _Empty('savedEmptyMaterials');
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => StreamBuilder<Listing?>(
              stream: Db.instance.listing(items[i].refId),
              builder: (context, l) {
                final listing = l.data;
                if (l.connectionState == ConnectionState.waiting && listing == null) {
                  return const SizedBox(height: 96, child: LoadingView());
                }
                if (listing == null || !listing.isLive) {
                  return _removable(
                    context,
                    'listing',
                    items[i].refId,
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: KCard(
                        child: Row(children: [
                          Icon(Icons.inventory_2_outlined, color: K.muted2),
                          const SizedBox(width: 12),
                          Expanded(child: Text(context.tr('noLongerAvailable'), style: T.body)),
                          SaveButton(type: 'listing', refId: items[i].refId),
                        ]),
                      ),
                    ),
                  );
                }
                return _removable(context, 'listing', listing.id, ListingTile(listing));
              },
            ),
          );
        },
      );
}

class _SavedSuppliers extends StatelessWidget {
  const _SavedSuppliers();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SavedItem>>(
        stream: ExtrasDb.instance.savedItems('supplier'),
        builder: (context, snap) {
          if (snap.hasError) return MessageView(icon: Icons.cloud_off, title: firestoreError(snap.error));
          if (!snap.hasData) return const LoadingView();
          final items = snap.data!;
          if (items.isEmpty) return const _Empty('savedEmptySuppliers');
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => StreamBuilder<Supplier?>(
              stream: Db.instance.supplier(items[i].refId),
              builder: (context, s) {
                final sup = s.data;
                if (s.connectionState == ConnectionState.waiting && sup == null) {
                  return const SizedBox(height: 76, child: LoadingView());
                }
                return _removable(
                  context,
                  'supplier',
                  items[i].refId,
                  KCard(
                    onTap: sup == null || sup.verification == 'suspended' ? null : () => context.push('/supplier/${sup.id}'),
                    child: Row(children: [
                      sup == null ? SupplierAvatar('?', size: 48) : SupplierLogo(sup, size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: sup == null || sup.verification == 'suspended'
                            ? Text(context.tr('noLongerAvailable'), style: T.body)
                            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(sup.name, style: T.h3),
                                Text(sup.place, style: T.small),
                                const SizedBox(height: 4),
                                VerifiedPill(verified: sup.isVerified),
                              ]),
                      ),
                      SaveButton(type: 'supplier', refId: items[i].refId),
                    ]),
                  ),
                );
              },
            ),
          );
        },
      );
}
