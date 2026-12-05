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
import 'listing_screen.dart' show callSupplier;
import '../../widgets/supplier_media.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: context.tr('allIndustries'), subtitle: context.tr('allIndustriesSub'), showBack: false),
      body: StreamBuilder<List<MatCategory>>(
        stream: Db.instance.categories(),
        builder: (context, snap) {
          if (snap.hasError) return MessageView(icon: Icons.error_outline, title: firestoreError(snap.error));
          final cats = snap.data;
          if (cats == null) return const LoadingView();
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05,
            ),
            itemCount: cats.length,
            itemBuilder: (_, i) {
              final c = cats[i];
              return GestureDetector(
                onTap: () => context.push('/category/${c.id}'),
                child: ClipRRect(
                  borderRadius: K.r18,
                  child: Stack(fit: StackFit.expand, children: [
                    AssetPhoto(c.image, radius: 0),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00000000), Color(0xCC2A1E17)],
                          stops: [0.35, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name(context.isNepali),
                            style: const TextStyle(color: K.white, fontSize: 17, fontWeight: FontWeight.w800)),
                        Text('${c.listingCount} ${context.tr('materialsCount')}',
                            style: const TextStyle(color: Color(0xFFF1E3DA), fontSize: 12)),
                      ]),
                    ),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// One industry: its materials (grouped) and suppliers nearby.
class CategoryScreen extends StatelessWidget {
  const CategoryScreen({super.key, required this.categoryId});
  final String categoryId;

  @override
  Widget build(BuildContext context) {
    final here = context.watch<AppState>().place?.point;
    return Scaffold(
      backgroundColor: K.cream,
      body: StreamBuilder<MatCategory?>(
        stream: Db.instance.category(categoryId),
        builder: (context, catSnap) {
          final cat = catSnap.data;
          return StreamBuilder<List<Listing>>(
            stream: Db.instance.listingsByCategory(categoryId),
            builder: (context, snap) {
              if (snap.hasError) return MessageView(icon: Icons.error_outline, title: firestoreError(snap.error));
              final listings = snap.data;
              // group by material
              final groups = <String, List<Listing>>{};
              for (final l in listings ?? const <Listing>[]) {
                groups.putIfAbsent(l.materialKey, () => []).add(l);
              }
              // suppliers in this category
              final sups = <String, Listing>{};
              for (final l in listings ?? const <Listing>[]) {
                sups.putIfAbsent(l.supplierId, () => l);
              }
              final supList = sups.values.toList()
                ..sort((a, b) => (a.distanceFrom(here) ?? 1e9).compareTo(b.distanceFrom(here) ?? 1e9));

              return CustomScrollView(slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 190,
                  backgroundColor: K.inkBg,
                  leading: const KBackButton(color: K.white),
                  flexibleSpace: FlexibleSpaceBar(
                    titlePadding: const EdgeInsetsDirectional.only(start: 56, bottom: 14),
                    title: Text(cat?.name(context.isNepali) ?? '',
                        style: const TextStyle(color: K.white, fontWeight: FontWeight.w800)),
                    background: Stack(fit: StackFit.expand, children: [
                      AssetPhoto(cat?.image ?? 'categories/$categoryId', radius: 0),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x332A1E17), Color(0xE62A1E17)],
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
                if (listings == null)
                  const SliverFillRemaining(child: LoadingView())
                else if (listings.isEmpty)
                  SliverFillRemaining(
                    child: MessageView(
                      icon: Icons.inventory_2_outlined,
                      title: context.tr('noMaterialsYet'),
                      message: context.tr('noMaterialsYetSub'),
                    ),
                  )
                else ...[
                  SliverToBoxAdapter(child: SectionHeader(context.tr('popularMaterials'))),
                  SliverList.builder(
                    itemCount: groups.length,
                    itemBuilder: (_, i) {
                      final items = groups.values.elementAt(i);
                      final first = items.first;
                      final prices = items.where((e) => e.price != null).map((e) => e.price!).toList()..sort();
                      final range = prices.isEmpty ? context.tr('requestQuote') : '${context.tr('from')} ${npr(prices.first)} /${first.unit}';
                      return KCard(
                        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        padding: const EdgeInsets.all(10),
                        onTap: () => context.push('/material/${first.materialKey}'),
                        child: Row(children: [
                          ListingImage(first, width: 60, height: 60, radius: 12),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(first.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                              Text('${items.length} ${context.tr('suppliersCount')} · $range', style: T.small),
                            ]),
                          ),
                          Icon(Icons.chevron_right, color: K.muted2),
                        ]),
                      );
                    },
                  ),
                  SliverToBoxAdapter(child: SectionHeader(context.tr('topSuppliersNearby'))),
                  SliverList.builder(
                    itemCount: supList.length,
                    itemBuilder: (_, i) {
                      final l = supList[i];
                      final km = l.distanceFrom(here);
                      return KCard(
                        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        padding: const EdgeInsets.all(10),
                        onTap: () => context.push('/supplier/${l.supplierId}'),
                        child: Row(children: [
                          SupplierAvatar(l.supplierInitials, size: 44),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(l.supplierName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                              Text('${l.supplierPlace}${km != null ? ' · ${formatKm(km)}' : ''}', style: T.small),
                            ]),
                          ),
                          VerifiedPill(verified: l.supplierVerified),
                        ]),
                      );
                    },
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ]);
            },
          );
        },
      ),
    );
  }
}

/// "Find suppliers": search, filters (verified, distance, category), sort, and supplier cards.
class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  bool _verifiedOnly = true;
  double? _withinKm; // null = any distance
  String? _categoryId; // null = all categories
  bool _nearestFirst = false; // false = top rated
  String _q = '';

  static const _distances = <double?>[null, 5, 10, 25, 50];

  Future<void> _pickDistance(bool hasLocation) async {
    if (!hasLocation) {
      context.toast(context.trNow('fsNeedLocation'));
      return;
    }
    final v = await showModalBottomSheet<(double?,)?>(
      context: context,
      backgroundColor: K.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _PickSheet<double?>(
        title: context.tr('fsDistance'),
        value: _withinKm,
        options: [for (final d in _distances) (d, d == null ? context.tr('fsAnyDistance') : '${context.tr('fsWithin')} ${d.toInt()} km')],
      ),
    );
    if (v != null) setState(() => _withinKm = v.$1);
  }

  Future<void> _pickCategory(List<MatCategory> cats, bool ne) async {
    final v = await showModalBottomSheet<(String?,)?>(
      context: context,
      backgroundColor: K.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _PickSheet<String?>(
        title: context.tr('fsCategory'),
        value: _categoryId,
        options: [(null, context.tr('fsAllCategories')), for (final c in cats) (c.id, ne ? c.nameNe : c.nameEn)],
      ),
    );
    if (v != null) setState(() => _categoryId = v.$1);
  }

  Future<void> _pickSort() async {
    final v = await showModalBottomSheet<(bool,)?>(
      context: context,
      backgroundColor: K.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _PickSheet<bool>(
        title: context.tr('fsSortBy'),
        value: _nearestFirst,
        options: [(false, context.tr('fsTopRated')), (true, context.tr('fsNearest'))],
      ),
    );
    if (v != null) setState(() => _nearestFirst = v.$1);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final here = app.place?.point;
    final ne = app.isNepali;
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: context.tr('findSuppliers'), subtitle: ne ? 'Find suppliers' : 'सप्लायर खोज्नुहोस्'),
      body: StreamBuilder<List<MatCategory>>(
        stream: Db.instance.categories(),
        builder: (context, cSnap) => StreamBuilder<List<Listing>>(
          stream: Db.instance.visibleListings(),
          builder: (context, lSnap) => StreamBuilder<List<Supplier>>(
            stream: Db.instance.suppliers(),
            builder: (context, snap) {
              if (snap.hasError) return MessageView(icon: Icons.error_outline, title: firestoreError(snap.error));
              final all = snap.data;
              if (all == null) return const LoadingView();
              final cats = cSnap.data ?? const <MatCategory>[];
              final catName = {for (final c in cats) c.id: ne ? c.nameNe : c.nameEn};

              // Materials per supplier: a count, and their names for searching.
              final count = <String, int>{};
              final names = <String, StringBuffer>{};
              for (final l in lSnap.data ?? const <Listing>[]) {
                count[l.supplierId] = (count[l.supplierId] ?? 0) + 1;
                (names[l.supplierId] ??= StringBuffer()).write(' ${l.name} ${l.grade}');
              }

              double? km(Supplier s) => (here == null || s.geo == null) ? null : distanceKm(here, s.geo!);
              final q = _q.trim().toLowerCase();
              final list = all.where((s) {
                if (_verifiedOnly && !s.isVerified) return false;
                if (_categoryId != null && !s.categories.contains(_categoryId)) return false;
                if (_withinKm != null) {
                  final d = km(s);
                  if (d == null || d > _withinKm!) return false;
                }
                if (q.isNotEmpty) {
                  final hay = '${s.name} ${s.type} ${s.area} ${s.city} ${s.about} '
                          '${s.categories.map((c) => catName[c] ?? c).join(' ')} ${names[s.id] ?? ''}'
                      .toLowerCase();
                  if (!q.split(RegExp(r'\s+')).every(hay.contains)) return false;
                }
                return true;
              }).toList();
              int byDistance(Supplier a, Supplier b) => (km(a) ?? 1e9).compareTo(km(b) ?? 1e9);
              list.sort(_nearestFirst
                  ? byDistance
                  : (a, b) {
                      final r = b.rating.compareTo(a.rating);
                      if (r != 0) return r;
                      final n = b.reviews.compareTo(a.reviews);
                      return n != 0 ? n : byDistance(a, b);
                    });

              final place = app.placeLabel();
              return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: TextField(
                    onChanged: (v) => setState(() => _q = v),
                    textInputAction: TextInputAction.search,
                    decoration: kInput(hint: context.tr('fsSearchHint'), icon: Icons.search),
                  ),
                ),
                SizedBox(
                  height: 40,
                  child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                    _Chip(
                      label: context.tr('verified'),
                      selected: _verifiedOnly,
                      icon: _verifiedOnly ? Icons.check : null,
                      onTap: () => setState(() => _verifiedOnly = !_verifiedOnly),
                    ),
                    _Chip(
                      label: _withinKm == null ? context.tr('fsAnyDistance') : '${context.tr('fsWithin')} ${_withinKm!.toInt()} km',
                      selected: _withinKm != null,
                      dropdown: true,
                      onTap: () => _pickDistance(here != null),
                    ),
                    _Chip(
                      label: _categoryId == null ? context.tr('fsCategory') : (catName[_categoryId] ?? _categoryId!),
                      selected: _categoryId != null,
                      dropdown: true,
                      onTap: () => _pickCategory(cats, ne),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
                  child: Row(children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: '${list.length} ${_verifiedOnly ? context.tr('fsVerifiedSuppliers') : context.tr('suppliersCount')}',
                              style: TextStyle(fontWeight: FontWeight.w800, color: K.ink)),
                          if (here != null) TextSpan(text: ' ${context.tr('fsNear')} $place'),
                        ]),
                        style: T.small,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton(
                      onPressed: _pickSort,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(_nearestFirst ? context.tr('fsNearest') : context.tr('fsTopRated'),
                            style: TextStyle(color: K.ink, fontWeight: FontWeight.w800, fontSize: 14)),
                        Icon(Icons.arrow_drop_down, color: K.ink),
                      ]),
                    ),
                  ]),
                ),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: MessageView(icon: Icons.storefront_outlined, title: context.tr('fsNoneFound')),
                  ),
                for (final s in list)
                  _SupplierCard(
                    supplier: s,
                    km: km(s),
                    materials: count[s.id] ?? 0,
                    line: s.about.isNotEmpty
                        ? s.about
                        : [s.type, ...s.categories.map((c) => catName[c] ?? c)].where((x) => x.isNotEmpty).join(' · '),
                  ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap, this.icon, this.dropdown = false});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool dropdown;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? K.white : K.ink;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? K.crimson : K.surface,
        shape: StadiumBorder(side: BorderSide(color: selected ? K.crimson : K.line2)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(icon, size: 16, color: fg)),
              Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 14)),
              if (dropdown) Icon(Icons.arrow_drop_down, size: 20, color: fg),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet with a list of choices; returns the chosen value wrapped in a record
/// so that "null" (e.g. Any distance) can be told apart from "closed without choosing".
class _PickSheet<V> extends StatelessWidget {
  const _PickSheet({required this.title, required this.value, required this.options});
  final String title;
  final V value;
  final List<(V, String)> options;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 16, 8, 12), children: [
            Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: Text(title, style: T.h2)),
            for (final (v, label) in options)
              ListTile(
                title: Text(label, style: TextStyle(fontWeight: v == value ? FontWeight.w800 : FontWeight.w600, color: K.ink)),
                trailing: v == value ? Icon(Icons.check_circle, color: K.crimson) : null,
                onTap: () => Navigator.pop(context, (v,)),
              ),
          ]),
        ),
      );
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({required this.supplier, required this.km, required this.materials, required this.line});
  final Supplier supplier;
  final double? km;
  final int materials;
  final String line;

  @override
  Widget build(BuildContext context) {
    final s = supplier;
    final rating = s.reviews == 0 ? context.tr('ratingNew') : '★ ${s.rating.toStringAsFixed(1)}';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: K.surface, borderRadius: K.r18, border: Border.all(color: K.line)),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/supplier/${s.id}'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SupplierCover(s,
                builder: (img) => img == null
                    ? const SizedBox.shrink()
                    : Image(image: img, height: 92, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SupplierLogo(s, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(
                          child: Text(s.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: K.ink)),
                        ),
                        const SizedBox(width: 6),
                        if (s.isVerified)
                          Icon(Icons.verified_user_outlined, size: 17, color: K.green, semanticLabel: context.tr('verified'))
                        else
                          VerifiedPill(verified: false),
                      ]),
                      if (line.isNotEmpty) Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.small),
                      const SizedBox(height: 2),
                      Text(
                        [s.place, if (km != null) formatKm(km!), rating].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.tiny,
                      ),
                      const SizedBox(height: 4),
                      Text('$materials ${context.tr('fsMaterialsListed')}',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: K.crimson)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => callSupplier(context, s.name, s.businessPhone),
                      icon: Icon(Icons.call_outlined, size: 18, color: K.ink),
                      label: Text(context.tr('fsCall'), style: TextStyle(color: K.ink, fontWeight: FontWeight.w800)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        side: BorderSide(color: K.line2, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: K.r14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => context.push('/supplier/${s.id}'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        backgroundColor: K.inkBg,
                        foregroundColor: K.white,
                        shape: RoundedRectangleBorder(borderRadius: K.r14),
                      ),
                      child: Text(context.tr('fsViewProfile'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
