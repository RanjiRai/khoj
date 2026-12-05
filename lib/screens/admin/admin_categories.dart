import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../widgets/common.dart';
import '../supplier/listing_form_screen.dart' show listingPictures;
import 'admin_shell.dart';

/// Categories: list with listing / supplier counts, and Add / Edit window.
class AdminCategoriesScreen extends StatefulWidget {
  const AdminCategoriesScreen({super.key});

  @override
  State<AdminCategoriesScreen> createState() => _AdminCategoriesScreenState();
}

class _AdminCategoriesScreenState extends State<AdminCategoriesScreen> {
  String _q = '';

  void _edit(List<MatCategory> all, MatCategory? c, Map<String, int> listingCount) {
    showDialog<void>(
      context: context,
      barrierColor: const Color(0x802A1E17),
      builder: (_) => _CategoryDialog(
        category: c,
        nextOrder: all.isEmpty ? 1 : all.map((x) => x.order).reduce((a, b) => a > b ? a : b) + 1,
        listings: c == null ? 0 : (listingCount[c.id] ?? 0),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MatCategory>>(
      stream: AdminDb.instance.allCategories(),
      builder: (context, cSnap) => StreamBuilder<List<Listing>>(
        stream: AdminDb.instance.allListings(),
        builder: (context, lSnap) {
          final cats = cSnap.data ?? const <MatCategory>[];
          final listings = lSnap.data ?? const <Listing>[];
          final listingCount = <String, int>{};
          final supplierSets = <String, Set<String>>{};
          for (final l in listings) {
            listingCount[l.categoryId] = (listingCount[l.categoryId] ?? 0) + 1;
            (supplierSets[l.categoryId] ??= {}).add(l.supplierId);
          }
          final q = _q.trim().toLowerCase();
          final shown = cats.where((c) => q.isEmpty || '${c.nameEn} ${c.nameNe} ${c.id}'.toLowerCase().contains(q)).toList();

          return AdminPage(
            crumb: 'Categories',
            title: 'Categories',
            actions: [AdminButton('Add category', icon: Icons.add, onPressed: () => _edit(cats, null, listingCount))],
            children: [
              AdminSearch(hint: 'Search categories…', onChanged: (v) => setState(() => _q = v)),
              const SizedBox(height: 14),
              if (cSnap.hasError)
                AdminPanel(child: Text(firestoreError(cSnap.error), style: TextStyle(color: K.error)))
              else if (!cSnap.hasData)
                const AdminPanel(child: LoadingView())
              else
                AdminTable(
                  columns: const [
                    AdminCol('Category', flex: 4),
                    AdminCol('Nepali', flex: 3),
                    AdminCol('Listings', flex: 2),
                    AdminCol('Suppliers', flex: 2),
                    AdminCol('Status', width: 120),
                    AdminCol('Action', width: 70, alignEnd: true),
                  ],
                  empty: 'No categories match.',
                  onTap: (i) => _edit(cats, shown[i], listingCount),
                  rows: [
                    for (final c in shown)
                      [
                        Row(children: [
                          AssetPhoto(c.image, width: 36, height: 36, radius: 8),
                          const SizedBox(width: 10),
                          Expanded(child: Text(c.nameEn, style: const TextStyle(fontWeight: FontWeight.w800))),
                        ]),
                        Text(c.nameNe),
                        Text('${listingCount[c.id] ?? 0}'),
                        Text('${supplierSets[c.id]?.length ?? 0}'),
                        !c.active
                            ? const AdminTag('Hidden', TagKind.grey)
                            : c.featured
                                ? const AdminTag('Featured', TagKind.crimson)
                                : const AdminTag('Active', TagKind.green),
                        AdminLink('Edit →', onTap: () => _edit(cats, c, listingCount)),
                      ],
                  ],
                ),
              const SizedBox(height: 10),
              Text('Showing ${shown.length} of ${cats.length}', style: T.small),
            ],
          );
        },
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({required this.category, required this.nextOrder, required this.listings});
  final MatCategory? category;
  final int nextOrder;
  final int listings;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final _en = TextEditingController(text: widget.category?.nameEn ?? '');
  late final _ne = TextEditingController(text: widget.category?.nameNe ?? '');
  late final _order = TextEditingController(text: '${widget.category?.order ?? widget.nextOrder}');
  late String _image = widget.category?.image ?? listingPictures.firstWhere((p) => p.startsWith('categories/'));
  late bool _featured = widget.category?.featured ?? false;
  late bool _active = widget.category?.active ?? true;
  String? _enError;
  String? _neError;
  bool _busy = false;

  @override
  void dispose() {
    _en.dispose();
    _ne.dispose();
    _order.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _enError = _en.text.trim().length < 2 ? 'Add the English name.' : null;
      _neError = _ne.text.trim().isEmpty ? 'Add the Nepali name.' : null;
    });
    if (_enError != null || _neError != null) return;
    setState(() => _busy = true);
    try {
      await AdminDb.instance.saveCategory(
        id: widget.category?.id,
        nameEn: _en.text,
        nameNe: _ne.text,
        image: _image,
        featured: _featured,
        active: _active,
        order: int.tryParse(_order.text.trim()) ?? widget.nextOrder,
      );
      if (!mounted) return;
      Navigator.pop(context);
      context.toast(widget.category == null ? 'Category added' : 'Category saved');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.toast(firestoreError(e), error: true);
    }
  }

  Future<void> _delete() async {
    final c = widget.category!;
    if (widget.listings > 0) {
      context.toast('${widget.listings} listings use this category. Hide it instead of deleting.', error: true);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Delete “${c.nameEn}”?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text('Delete', style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AdminDb.instance.deleteCategory(c.id);
      if (!mounted) return;
      Navigator.pop(context);
      context.toast('Category deleted');
    } catch (e) {
      if (mounted) context.toast(firestoreError(e), error: true);
    }
  }

  Widget _label(String t) =>
      Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)));

  Widget _field(TextEditingController c, String hint, String? error) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          controller: c,
          decoration: kInput(hint: hint).copyWith(
            fillColor: error != null ? K.errorSoft : null,
            enabledBorder: error != null
                ? OutlineInputBorder(borderRadius: K.r14, borderSide: BorderSide(color: K.error, width: 1.5))
                : null,
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Icon(Icons.error_outline, size: 15, color: K.error),
              const SizedBox(width: 4),
              Text(error, style: TextStyle(color: K.error, fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final editing = widget.category != null;
    return Dialog(
      backgroundColor: K.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: Text(editing ? 'Edit category' : 'Add category',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              ),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _label('Name (English)'),
                  _field(_en, 'e.g. Paints & Coatings', _enError),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _label('Name (Nepali)'),
                  _field(_ne, 'e.g. रङ तथा कोटिङ', _neError),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 120,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _label('Order'),
                  TextField(controller: _order, keyboardType: TextInputType.number, decoration: kInput(hint: '1')),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _label('Cover picture'),
                  SizedBox(
                    height: 56,
                    child: ListView(scrollDirection: Axis.horizontal, children: [
                      for (final p in listingPictures)
                        GestureDetector(
                          onTap: () => setState(() => _image = p),
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              borderRadius: K.r12,
                              border: Border.all(color: p == _image ? K.crimson : Colors.transparent, width: 3),
                            ),
                            child: AssetPhoto(p, width: 50, height: 50, radius: 9),
                          ),
                        ),
                    ]),
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: K.crimson,
              value: _featured,
              onChanged: (v) => setState(() => _featured = v),
              title: const Text('Show on buyer home (featured)', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: K.crimson,
              value: _active,
              onChanged: (v) => setState(() => _active = v),
              title: const Text('Visible to buyers and suppliers', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('Turn off to hide this category without deleting it.', style: T.small),
            ),
            const SizedBox(height: 12),
            Row(children: [
              if (editing)
                TextButton.icon(
                  onPressed: _busy ? null : _delete,
                  icon: Icon(Icons.delete_outline, color: K.error),
                  label: Text('Delete', style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
                ),
              const Spacer(),
              AdminButton('Cancel', outlined: true, onPressed: _busy ? null : () => Navigator.pop(context)),
              const SizedBox(width: 8),
              AdminButton(_busy ? 'Saving…' : 'Save category', onPressed: _busy ? null : _save),
            ]),
          ]),
        ),
      ),
    );
  }
}
