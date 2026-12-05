import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/extras_widgets.dart';
import '../../widgets/listing_tile.dart';
import '../../widgets/supplier_media.dart';
import '../account/settings_screens.dart' show AnnouncementBanner;

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = context.watch<AuthController>().profile;
    final firstName = (user?.name ?? '').split(' ').first;
    final top = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: K.cream,
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, top + 12, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const KhojLogo(size: 38, radius: 12),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => context.push('/location?fromSettings=1'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.tr('deliverTo'), style: T.tiny),
                      Row(children: [
                        Icon(app.usingGps ? Icons.my_location : Icons.location_on, size: 16, color: K.crimson),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(app.placeLabel(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        ),
                        Icon(Icons.keyboard_arrow_down, size: 18, color: K.muted),
                      ]),
                    ]),
                  ),
                ),
                const NotificationBell(),
                const LangPill(),
              ]),
              const SizedBox(height: 18),
              const AnnouncementBanner(),
              Text(
                firstName.isEmpty ? context.tr('homeHello') : '${context.tr('namaste')}, $firstName',
                style: T.small.copyWith(fontSize: 15),
              ),
              Text(context.tr('homeH1'), style: T.h1),
              const SizedBox(height: 14),
              // Search bar (opens the search screen)
              GestureDetector(
                onTap: () => context.push('/search'),
                child: Container(
                  height: 56,
                  padding: const EdgeInsets.fromLTRB(16, 0, 7, 0),
                  decoration: BoxDecoration(color: K.surface, borderRadius: K.r18, boxShadow: K.shadow(0.1)),
                  child: Row(children: [
                    Icon(Icons.search, color: K.ink),
                    const SizedBox(width: 10),
                    Expanded(child: Text(context.tr('searchHint'), style: TextStyle(color: K.muted2, fontSize: 16))),
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(color: K.crimson, borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.tune, color: K.white, size: 20),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: SectionHeader(
            context.tr('browseIndustries'),
            action: context.tr('seeAll'),
            onAction: () => context.go('/categories'),
          ),
        ),
        SliverToBoxAdapter(
          child: StreamBuilder<List<MatCategory>>(
            stream: Db.instance.categories(),
            builder: (context, snap) {
              if (snap.hasError) {
                return Padding(padding: const EdgeInsets.all(20), child: Text(firestoreError(snap.error), style: T.small));
              }
              final cats = snap.data;
              if (cats == null) return const SizedBox(height: 200, child: LoadingView());
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.78,
                ),
                itemCount: cats.length,
                itemBuilder: (_, i) => CategoryTile(cats[i]),
              );
            },
          ),
        ),
        SliverToBoxAdapter(
          child: SectionHeader(
            context.tr('browseSuppliers'),
            action: context.tr('seeAll'),
            onAction: () => context.push('/suppliers'),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 84,
            child: StreamBuilder<List<Supplier>>(
              stream: Db.instance.suppliers(),
              builder: (context, snap) {
                final list = [...(snap.data ?? const <Supplier>[])];
                final here = app.place?.point;
                if (here != null) {
                  list.sort((a, b) => (a.geo == null ? 1e9 : distanceKm(here, a.geo!))
                      .compareTo(b.geo == null ? 1e9 : distanceKm(here, b.geo!)));
                }
                if (list.isEmpty) return const SizedBox();
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: list.length > 10 ? 10 : list.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => _SupplierChip(list[i]),
                );
              },
            ),
          ),
        ),
        SliverToBoxAdapter(child: SectionHeader(context.tr('freshStock'))),
        StreamBuilder<List<Listing>>(
          stream: Db.instance.freshListings(limit: 60),
          builder: (context, snap) {
            if (snap.hasError) {
              return SliverToBoxAdapter(
                child: Padding(padding: const EdgeInsets.all(20), child: Text(firestoreError(snap.error), style: T.small)),
              );
            }
            final all = snap.data;
            if (all == null) return const SliverToBoxAdapter(child: LoadingView());
            // Nearest first (by the buyer's GPS position or chosen city); newest first if no location.
            final here = app.place?.point;
            final list = [...all];
            if (here != null) {
              list.sort((a, b) => (a.distanceFrom(here) ?? 1e9).compareTo(b.distanceFrom(here) ?? 1e9));
            }
            final shown = list.take(12).toList();
            final nearest = shown.isEmpty ? null : shown.first.distanceFrom(here);
            return SliverMainAxisGroup(slivers: [
              if (nearest != null && nearest > 50)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: K.ochreSoft, borderRadius: K.r14),
                    child: Text('${context.tr('nothingClose')} ${formatKm(nearest)}.',
                        style: TextStyle(color: K.ochreText, fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ),
              SliverList.builder(itemCount: shown.length, itemBuilder: (_, i) => ListingTile(shown[i])),
            ]);
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 20)),
      ]),
    );
  }
}

class CategoryTile extends StatelessWidget {
  const CategoryTile(this.cat, {super.key});
  final MatCategory cat;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => context.push('/category/${cat.id}'),
        child: Column(children: [
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(borderRadius: K.r18, boxShadow: K.shadow(0.06)),
              child: AssetPhoto(cat.image, radius: 18),
            ),
          ),
          const SizedBox(height: 6),
          Text(cat.name(context.isNepali),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _SupplierChip extends StatelessWidget {
  const _SupplierChip(this.s);
  final Supplier s;

  @override
  Widget build(BuildContext context) {
    final here = context.watch<AppState>().place?.point;
    final km = (here == null || s.geo == null) ? null : distanceKm(here, s.geo!);
    return SizedBox(
      width: 236,
      child: KCard(
        padding: const EdgeInsets.all(10),
        onTap: () => context.push('/supplier/${s.id}'),
        child: Row(children: [
          SupplierLogo(s, size: 52),
          const SizedBox(width: 10),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              Text('${s.area}${km != null ? ' · ${formatKm(km)}' : ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: T.tiny),
              const SizedBox(height: 3),
              Row(children: [
                VerifiedPill(verified: s.isVerified),
                const SizedBox(width: 6),
                Text(s.reviews == 0 ? context.tr('ratingNew') : '★ ${s.rating.toStringAsFixed(1)}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: K.ochre)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
