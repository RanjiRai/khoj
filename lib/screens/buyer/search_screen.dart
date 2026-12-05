import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_tile.dart';

enum SortBy { nearest, cheapest, newest }

class SearchFilters {
  bool verifiedOnly = false;
  bool inStockOnly = false;
  double? maxKm; // null = any
  String? categoryId;
  SortBy sort = SortBy.nearest;

  int get activeCount =>
      (verifiedOnly ? 1 : 0) + (inStockOnly ? 1 : 0) + (maxKm != null ? 1 : 0) + (categoryId != null ? 1 : 0);
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery});
  final String? initialQuery;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _q = TextEditingController(text: widget.initialQuery ?? '');
  final _filters = SearchFilters();
  List<Listing>? _results;
  bool _loading = false;
  String? _error;
  String _lastQuery = '';

  @override
  void initState() {
    super.initState();
    if ((widget.initialQuery ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _run(widget.initialQuery!));
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _run(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _lastQuery = q;
    });
    await context.read<AppState>().addRecentSearch(q);
    try {
      final r = await Db.instance.search(q);
      if (!mounted) return;
      setState(() {
        _results = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = firestoreError(e);
      });
    }
  }

  List<Listing> _apply(List<Listing> input) {
    final here = context.read<AppState>().place?.point;
    final f = _filters;
    final list = input.where((l) {
      if (f.verifiedOnly && !l.supplierVerified) return false;
      if (f.inStockOnly && l.stock == Stock.out) return false;
      if (f.categoryId != null && l.categoryId != f.categoryId) return false;
      if (f.maxKm != null) {
        final km = l.distanceFrom(here);
        if (km == null || km > f.maxKm!) return false;
      }
      return true;
    }).toList();
    switch (f.sort) {
      case SortBy.nearest:
        list.sort((a, b) => (a.distanceFrom(here) ?? 1e9).compareTo(b.distanceFrom(here) ?? 1e9));
      case SortBy.cheapest:
        list.sort((a, b) => (a.price ?? 1e12).compareTo(b.price ?? 1e12));
      case SortBy.newest:
        list.sort((a, b) => (b.updatedAt ?? DateTime(2000)).compareTo(a.updatedAt ?? DateTime(2000)));
    }
    return list;
  }

  Future<void> _openFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: K.cream,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _FilterSheet(filters: _filters, onChanged: () => setState(() {})),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final shown = _results == null ? null : _apply(_results!);
    return Scaffold(
      backgroundColor: K.cream,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 16, 6),
            child: Row(children: [
              const KBackButton(),
              Expanded(
                child: TextField(
                  controller: _q,
                  autofocus: widget.initialQuery == null,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _run,
                  onChanged: (_) => setState(() {}),
                  decoration: kInput(
                    hint: context.tr('searchHint'),
                    icon: Icons.search,
                    suffix: _q.text.isEmpty
                        ? null
                        : IconButton(
                            icon: Icon(Icons.close, size: 18, color: K.muted),
                            onPressed: () => setState(() {
                              _q.clear();
                              _results = null;
                            }),
                          ),
                  ),
                ),
              ),
            ]),
          ),
          if (_results != null || _loading)
            SizedBox(
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                _chip(
                  icon: Icons.tune,
                  label: _filters.activeCount == 0
                      ? context.tr('filters')
                      : '${context.tr('filters')} (${_filters.activeCount})',
                  on: _filters.activeCount > 0,
                  onTap: _openFilters,
                ),
                _chip(
                  label: context.tr('verifiedOnly'),
                  on: _filters.verifiedOnly,
                  onTap: () => setState(() => _filters.verifiedOnly = !_filters.verifiedOnly),
                ),
                _chip(
                  label: context.tr('inStock'),
                  on: _filters.inStockOnly,
                  onTap: () => setState(() => _filters.inStockOnly = !_filters.inStockOnly),
                ),
                _chip(
                  label: context.tr('within10'),
                  on: _filters.maxKm == 10,
                  onTap: () => setState(() => _filters.maxKm = _filters.maxKm == 10 ? null : 10),
                ),
              ]),
            ),
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? MessageView(icon: Icons.error_outline, title: _error!)
                    : shown == null
                        ? _Suggestions(onPick: (s) {
                            _q.text = s;
                            _run(s);
                          }, recent: app.recentSearches, onClear: app.clearRecentSearches)
                        : shown.isEmpty
                            ? MessageView(
                                icon: Icons.search_off,
                                title: '${context.tr('noResultsFor')} “$_lastQuery”',
                                message: context.tr('noResultsSub'),
                              )
                            : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(20, 6, 16, 10),
                                  child: Row(children: [
                                    Expanded(
                                      child: Text('${shown.length} ${context.tr('resultsNear')} ${app.placeLabel()}',
                                          style: T.small),
                                    ),
                                    PopupMenuButton<SortBy>(
                                      initialValue: _filters.sort,
                                      onSelected: (v) => setState(() => _filters.sort = v),
                                      itemBuilder: (_) => [
                                        PopupMenuItem(value: SortBy.nearest, child: Text(context.trNow('nearestFirst'))),
                                        PopupMenuItem(value: SortBy.cheapest, child: Text(context.trNow('cheapestFirst'))),
                                        PopupMenuItem(value: SortBy.newest, child: Text(context.trNow('recentlyUpdated'))),
                                      ],
                                      child: Row(children: [
                                        Icon(Icons.swap_vert, size: 18, color: K.crimson),
                                        Text(
                                          switch (_filters.sort) {
                                            SortBy.nearest => context.tr('nearestFirst'),
                                            SortBy.cheapest => context.tr('cheapestFirst'),
                                            SortBy.newest => context.tr('recentlyUpdated'),
                                          },
                                          style: TextStyle(color: K.crimson, fontWeight: FontWeight.w700, fontSize: 14),
                                        ),
                                      ]),
                                    ),
                                  ]),
                                ),
                                for (final l in shown) ListingTile(l),
                              ]),
          ),
        ]),
      ),
    );
  }

  Widget _chip({IconData? icon, required String label, required bool on, required VoidCallback onTap}) => Padding(
        padding: const EdgeInsets.only(right: 8, top: 6, bottom: 6),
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
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 16, color: on ? K.white : K.ink), const SizedBox(width: 5)],
              Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: on ? K.white : K.ink)),
            ]),
          ),
        ),
      );
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.onPick, required this.recent, required this.onClear});
  final ValueChanged<String> onPick;
  final List<String> recent;
  final VoidCallback onClear;

  static const popular = ['TMT rod 12mm', 'Cement', 'Binding wire', 'PVC pipe', 'Copper wire', 'Bricks', 'Cotton yarn'];

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(20, 10, 20, 20), children: [
        if (recent.isNotEmpty) ...[
          Row(children: [
            Expanded(child: Text(context.tr('recentSearches'), style: T.h3)),
            GestureDetector(
              onTap: onClear,
              child: Text(context.tr('clear'), style: TextStyle(color: K.crimson, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 4),
          for (final r in recent)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(Icons.history, color: K.muted2),
              title: Text(r, style: const TextStyle(fontSize: 15)),
              trailing: Icon(Icons.north_west, size: 16, color: K.muted2),
              onTap: () => onPick(r),
            ),
          const SizedBox(height: 14),
        ],
        Text(context.tr('popularSearches'), style: T.h3),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in popular)
            ActionChip(
              label: Text(p),
              backgroundColor: K.surface,
              side: BorderSide(color: K.line2),
              shape: const StadiumBorder(),
              onPressed: () => onPick(p),
            ),
        ]),
      ]);
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.filters, required this.onChanged});
  final SearchFilters filters;
  final VoidCallback onChanged;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  @override
  Widget build(BuildContext context) {
    final f = widget.filters;
    void update(VoidCallback fn) {
      setState(fn);
      widget.onChanged();
    }

    Widget option(String label, bool on, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 8, bottom: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: on,
            selectedColor: K.crimsonSoft,
            onSelected: (_) => onTap(),
          ),
        );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(width: 40, height: 4, decoration: BoxDecoration(color: K.line2, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 14),
          Text(context.tr('filters'), style: T.h2),
          const SizedBox(height: 14),
          Text(context.tr('distance'), style: T.h3),
          const SizedBox(height: 8),
          Wrap(children: [
            option('5 km', f.maxKm == 5, () => update(() => f.maxKm = 5)),
            option('10 km', f.maxKm == 10, () => update(() => f.maxKm = 10)),
            option('25 km', f.maxKm == 25, () => update(() => f.maxKm = 25)),
            option(context.tr('any'), f.maxKm == null, () => update(() => f.maxKm = null)),
          ]),
          const SizedBox(height: 6),
          Text(context.tr('category'), style: T.h3),
          const SizedBox(height: 8),
          StreamBuilder<List<MatCategory>>(
            stream: Db.instance.categories(),
            builder: (context, snap) => Wrap(children: [
              option(context.tr('all'), f.categoryId == null, () => update(() => f.categoryId = null)),
              for (final c in snap.data ?? const <MatCategory>[])
                option(c.name(context.isNepali), f.categoryId == c.id, () => update(() => f.categoryId = c.id)),
            ]),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: K.crimson,
            title: Text(context.tr('verifiedOnly'), style: T.h3),
            value: f.verifiedOnly,
            onChanged: (v) => update(() => f.verifiedOnly = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: K.crimson,
            title: Text(context.tr('hideOutOfStock'), style: T.h3),
            value: f.inStockOnly,
            onChanged: (v) => update(() => f.inStockOnly = v),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: KButton(
                label: context.tr('reset'),
                style: KButtonStyle.outline,
                height: 50,
                onPressed: () => update(() {
                  f.verifiedOnly = false;
                  f.inStockOnly = false;
                  f.maxKm = null;
                  f.categoryId = null;
                }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: KButton(label: context.tr('showResults'), height: 50, onPressed: () => Navigator.of(context).pop()),
            ),
          ]),
        ]),
      ),
    );
  }
}
