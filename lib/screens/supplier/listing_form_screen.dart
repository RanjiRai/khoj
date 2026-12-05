import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/tx.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_image.dart';
import '../auth/auth_header.dart' show ErrorBanner;
import 'supplier_shell.dart';

/// Pictures a supplier can pick for a listing (own photo upload needs Firebase Storage — later).
const listingPictures = [
  'materials/rebar',
  'materials/cement',
  'materials/bricks',
  'materials/binding-wire',
  'materials/pvc-pipe',
  'materials/copper-wire',
  'materials/control-board',
  'materials/cotton-yarn',
  'categories/construction',
  'categories/electronics',
  'categories/plastics',
  'categories/textiles',
  'categories/machinery',
  'categories/chemicals',
  'categories/agriculture',
  'categories/packaging',
];

const listingUnits = ['kg', 'bag', 'piece', 'coil', 'ton', 'metre', 'litre', 'sq ft', 'bundle', 'box', 'roll', 'set'];

/// Add a new listing ([listingId] == null) or edit an existing one.
class ListingFormScreen extends StatefulWidget {
  const ListingFormScreen({super.key, this.listingId});
  final String? listingId;

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _grade = TextEditingController();
  final _desc = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  final _minOrder = TextEditingController();
  final List<(TextEditingController, TextEditingController)> _specs = [];

  String? _categoryId;
  String _unit = 'kg';
  bool _quote = false; // "Request a quote" instead of a price
  Stock _stock = Stock.inStock;
  bool _published = true;
  String? _image; // built-in picture (used when there are no own photos)
  final List<Uint8List> _photos = []; // own photos, first = cover
  bool _photosChanged = false;
  bool _photosLoading = false;

  static const maxPhotos = 3;

  Listing? _original;
  bool _loading = false;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.listingId != null;

  @override
  void initState() {
    super.initState();
    if (_editing) {
      _loading = true;
      Db.instance.listing(widget.listingId!).first.then((l) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          if (l == null) {
            _error = tx('This listing no longer exists.');
            return;
          }
          _original = l;
          _name.text = l.name;
          _grade.text = l.grade;
          _desc.text = l.description;
          _minOrder.text = l.minOrder;
          _categoryId = l.categoryId;
          _unit = listingUnits.contains(l.unit) ? l.unit : 'kg';
          _quote = l.priceOnRequest;
          _min.text = _fmt(l.price);
          _max.text = l.priceMax == null || l.priceMax == l.price ? '' : _fmt(l.priceMax);
          _stock = l.stock;
          _published = l.published;
          _image = l.image;
          for (final e in l.specs.entries) {
            _specs.add((TextEditingController(text: e.key), TextEditingController(text: e.value)));
          }
        });
        if (l != null && l.photoCount > 0) _loadPhotos(l);
      }).catchError((Object e) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = firestoreError(e);
          });
        }
      });
    } else {
      _specs.add((TextEditingController(), TextEditingController()));
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _grade, _desc, _min, _max, _minOrder]) {
      c.dispose();
    }
    for (final (k, v) in _specs) {
      k.dispose();
      v.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPhotos(Listing l) async {
    setState(() => _photosLoading = true);
    final list = <Uint8List>[];
    for (var i = 0; i < l.photoCount && i < maxPhotos; i++) {
      final b = await ListingPhotos.load(l, i);
      if (b != null) list.add(b);
    }
    if (!mounted) return;
    setState(() {
      _photos
        ..clear()
        ..addAll(list);
      _photosLoading = false;
    });
  }

  /// Take or choose a photo. The phone shrinks it (max 1000 px, JPEG quality 65)
  /// so it fits in Firestore on the free plan.
  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: K.cream,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Icon(Icons.photo_camera_outlined, color: K.crimson),
            title: Text(tx('Take a photo'), style: T.h3),
            onTap: () => Navigator.pop(s, ImageSource.camera),
          ),
          ListTile(
            leading: Icon(Icons.photo_library_outlined, color: K.crimson),
            title: Text(tx('Choose from gallery'), style: T.h3),
            onTap: () => Navigator.pop(s, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (source == null) return;
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1000, maxHeight: 1000, imageQuality: 65);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 650000) {
        context.toast(tx('This photo is too large. Try another one.'), error: true);
        return;
      }
      setState(() {
        _photos.add(bytes);
        _photosChanged = true;
      });
    } catch (e) {
      debugPrint('KHOJ image_picker error: $e');
      if (mounted) context.toast('Could not open the camera or gallery: $e', error: true);
    }
  }

  void _removePhoto(int i) => setState(() {
        _photos.removeAt(i);
        _photosChanged = true;
      });

  void _makeCover(int i) => setState(() {
        final p = _photos.removeAt(i);
        _photos.insert(0, p);
        _photosChanged = true;
      });

  static String _fmt(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toInt().toString() : v.toString());
  static double? _parse(String s) => double.tryParse(s.replaceAll(',', '').trim());

  Future<void> _save() async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_categoryId == null) {
      setState(() => _error = tx('Choose a category.'));
      return;
    }
    final price = _quote ? null : _parse(_min.text);
    var priceMax = _quote ? null : _parse(_max.text);
    if (!_quote && price == null) {
      setState(() => _error = tx('Enter a price, or choose “Request a quote”.'));
      return;
    }
    if (priceMax != null && price != null && priceMax < price) {
      setState(() => _error = tx('Max price must be the same as or more than the min price.'));
      return;
    }
    priceMax ??= price;

    setState(() => _busy = true);
    try {
      final sid = mySupplierId(context, listen: false);
      final supplier = await Db.instance.supplier(sid).first;
      if (supplier == null) throw Exception(tx('Business profile not found.'));
      final cats = await Db.instance.categories().first;
      final cat = cats.where((c) => c.id == _categoryId).firstOrNull;
      final specs = <String, String>{
        for (final (k, v) in _specs)
          if (k.text.trim().isNotEmpty && v.text.trim().isNotEmpty) k.text.trim(): v.text.trim(),
      };
      final id = await Db.instance.saveListing(
        id: widget.listingId,
        supplier: supplier,
        categoryId: _categoryId!,
        categoryName: cat?.nameEn ?? '',
        name: _name.text,
        grade: _grade.text,
        unit: _unit,
        price: price,
        priceMax: priceMax,
        stock: _stock,
        minOrder: _minOrder.text,
        image: _image ?? cat?.image ?? 'categories/$_categoryId',
        description: _desc.text,
        specs: specs,
        published: _published,
        photos: _photosChanged ? List.of(_photos) : null,
        oldPhotoCount: _original?.photoCount ?? 0,
        oldPhotoVersion: _original?.photoVersion ?? 0,
      );
      if (!mounted) return;
      if (!_editing && _published) {
        context.pushReplacement('/sp/listing/$id/published');
      } else {
        context.toast(_editing ? tx('Changes saved') : tx('Saved as draft — buyers can’t see it yet'));
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = firestoreError(e);
        });
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tx('Delete this listing?')),
        content: Text('“${_name.text}” ${tx('will be removed for good. Old enquiries about it stay in your inbox.')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tx('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(tx('Delete'), style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await Db.instance.deleteListing(widget.listingId!, photoCount: _original?.photoCount ?? 0);
      if (!mounted) return;
      context.toast(tx('Listing deleted'));
      context.pop();
    } catch (e) {
      if (mounted) context.toast(firestoreError(e), error: true);
    }
  }

  Future<void> _pickPicture() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: K.cream,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (s) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tx('Choose a picture'), style: T.h2),
            Text(tx('Uploading your own photos comes in a later update.'), style: T.small),
            const SizedBox(height: 12),
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final p in listingPictures)
                  GestureDetector(
                    onTap: () => Navigator.pop(s, p),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: K.r12,
                        border: Border.all(color: p == _image ? K.crimson : Colors.transparent, width: 3),
                      ),
                      child: AssetPhoto(p, radius: 9),
                    ),
                  ),
              ],
            ),
          ]),
        ),
      ),
    );
    if (picked != null) setState(() => _image = picked);
  }

  @override
  Widget build(BuildContext context) {
    final hidden = _original?.hidden == true;
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(
        title: _editing ? tx('Edit listing') : tx('Add a listing'),
        subtitle: _editing ? _original?.name : tx('What you sell, price and stock'),
        actions: [
          if (_editing && _original != null)
            IconButton(tooltip: tx('Delete'), icon: Icon(Icons.delete_outline, color: K.error), onPressed: _delete),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : (_editing && _original == null)
              ? MessageView(icon: Icons.inventory_2_outlined, title: tx('Listing not found'), message: _error)
              : Form(
                  key: _form,
                  child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
                    if (hidden) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: K.errorSoft, borderRadius: K.r14),
                        child: Text(
                          '${tx('Hidden by Khoj admin')}${(_original!.hiddenReason ?? '').isEmpty ? '' : ': ${_original!.hiddenReason}'}. ' +
                          tx('Fix the problem and save — the admin will review it again.'),
                          style: TextStyle(color: K.error, fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.35),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // ---------------- basics
                    _Section(tx('1 · Basics')),
                    _Label('Photos · up to $maxPhotos'),
                    SizedBox(
                      height: 104,
                      child: _photosLoading
                          ? const LoadingView()
                          : ListView(scrollDirection: Axis.horizontal, children: [
                              for (var i = 0; i < _photos.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(right: 10),
                                  child: _PhotoTile(
                                    bytes: _photos[i],
                                    cover: i == 0,
                                    onRemove: () => _removePhoto(i),
                                    onMakeCover: i == 0 ? null : () => _makeCover(i),
                                  ),
                                ),
                              if (_photos.length < maxPhotos)
                                GestureDetector(
                                  onTap: _addPhoto,
                                  child: Container(
                                    width: 104,
                                    decoration: BoxDecoration(
                                      color: K.surface,
                                      borderRadius: K.r14,
                                      border: Border.all(color: K.crimson, width: 1.5),
                                    ),
                                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                      Icon(Icons.add_a_photo_outlined, color: K.crimson, size: 28),
                                      SizedBox(height: 4),
                                      Text(tx('Add photo'),
                                          style: TextStyle(fontWeight: FontWeight.w800, color: K.crimson, fontSize: 13)),
                                      Text(tx('Camera · Gallery'), style: T.tiny),
                                    ]),
                                  ),
                                ),
                            ]),
                    ),
                    const SizedBox(height: 6),
                    if (_photos.isEmpty)
                      Row(children: [
                        if (_image != null) ...[
                          AssetPhoto(_image!, width: 40, height: 40, radius: 8),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Text(
                            _image == null
                                ? tx('No photo? Buyers see the category picture.')
                                : tx('Using a built-in picture until you add a photo.'),
                            style: T.small,
                          ),
                        ),
                        TextButton(
                          onPressed: _pickPicture,
                          child: Text(tx('Built-in pictures'),
                              style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800)),
                        ),
                      ])
                    else
                      Text(tx('The first photo is the cover buyers see in lists.'), style: T.tiny),
                    const SizedBox(height: 14),
                    KField(
                      label: tx('Material name'),
                      controller: _name,
                      hint: tx('e.g. TMT Steel Rod 16mm'),
                      validator: (v) => (v ?? '').trim().length < 3 ? tx('Enter the material name.') : null,
                    ),
                    const SizedBox(height: 12),
                    KField(label: tx('Grade / type (optional)'), controller: _grade, hint: tx('e.g. Fe 550D, OPC 53, SDR 21')),
                    const SizedBox(height: 12),
                    _Label(tx('Category')),
                    StreamBuilder<List<MatCategory>>(
                      stream: Db.instance.categories(),
                      builder: (context, snap) {
                        final cats = snap.data ?? const <MatCategory>[];
                        final value = cats.any((c) => c.id == _categoryId) ? _categoryId : null;
                        return DropdownButtonFormField<String>(
                          key: ValueKey('cat-${cats.length}-$value'),
                          initialValue: value,
                          isExpanded: true,
                          decoration: kInput(hint: snap.hasData ? tx('Choose category') : tx('Loading…'), icon: Icons.category_outlined),
                          items: [for (final c in cats) DropdownMenuItem(value: c.id, child: Text(c.nameEn))],
                          onChanged: (v) => setState(() {
                            _categoryId = v;
                            if (_image == null && v != null) {
                              _image = cats.firstWhere((c) => c.id == v).image;
                            }
                          }),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    KField(
                      label: tx('Description'),
                      controller: _desc,
                      hint: tx('What it is, where it is used, certificates…'),
                      maxLines: 4,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 16),
                    _Label(tx('Specifications (optional)')),
                    for (var i = 0; i < _specs.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(children: [
                          Expanded(child: TextField(controller: _specs[i].$1, decoration: kInput(hint: tx('e.g. Diameter')))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: _specs[i].$2, decoration: kInput(hint: tx('e.g. 16 mm')))),
                          IconButton(
                            tooltip: tx('Remove'),
                            icon: Icon(Icons.close, color: K.muted),
                            onPressed: () => setState(() {
                              final (k, v) = _specs.removeAt(i);
                              k.dispose();
                              v.dispose();
                            }),
                          ),
                        ]),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _specs.add((TextEditingController(), TextEditingController()))),
                        icon: Icon(Icons.add, color: K.crimson),
                        label: Text(tx('Add specification'),
                            style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800)),
                      ),
                    ),

                    // ---------------- price & stock
                    const SizedBox(height: 8),
                    _Section(tx('2 · Price & stock')),
                    _Label(tx('Unit')),
                    DropdownButtonFormField<String>(
                      initialValue: _unit,
                      decoration: kInput(icon: Icons.straighten),
                      items: [for (final u in listingUnits) DropdownMenuItem(value: u, child: Text(u))],
                      onChanged: (v) => setState(() => _unit = v ?? 'kg'),
                    ),
                    const SizedBox(height: 14),
                    _Label(tx('Pricing')),
                    Row(children: [
                      _Choice(label: tx('Price'), on: !_quote, onTap: () => setState(() => _quote = false)),
                      const SizedBox(width: 8),
                      _Choice(label: tx('Request a quote'), on: _quote, onTap: () => setState(() => _quote = true)),
                    ]),
                    const SizedBox(height: 10),
                    if (!_quote)
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: KField(
                            label: '${tx('Min price')} (NPR/$_unit)',
                            controller: _min,
                            hint: 'e.g. 104',
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) {
                              final n = _parse(v ?? '');
                              return (n == null || n <= 0) ? tx('Enter a price') : null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: KField(
                            label: tx('Max price (optional)'),
                            controller: _max,
                            hint: 'e.g. 110',
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                      ])
                    else
                      Text(tx('Buyers send you their quantity and you reply with a price.'), style: T.small),
                    const SizedBox(height: 14),
                    _Label(tx('Availability')),
                    Row(children: [
                      _Choice(label: tx('In stock'), on: _stock == Stock.inStock, onTap: () => setState(() => _stock = Stock.inStock)),
                      const SizedBox(width: 8),
                      _Choice(label: tx('Low stock'), on: _stock == Stock.low, onTap: () => setState(() => _stock = Stock.low)),
                      const SizedBox(width: 8),
                      _Choice(label: tx('Out of stock'), on: _stock == Stock.out, onTap: () => setState(() => _stock = Stock.out)),
                    ]),
                    const SizedBox(height: 14),
                    KField(label: tx('Minimum order (optional)'), controller: _minOrder, hint: tx('e.g. 1 ton, 20 bags')),
                    const SizedBox(height: 14),
                    KCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: K.crimson,
                        value: _published,
                        onChanged: (v) => setState(() => _published = v),
                        title: Text(tx('Published'), style: T.h3),
                        subtitle: Text(
                          _published ? tx('Buyers can find it in search and categories.') : tx('Draft — hidden from buyers.'),
                          style: T.small,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(tx('Pickup / dispatch location comes from your business profile.'), style: T.tiny),
                    if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
                    const SizedBox(height: 18),
                    KButton(
                      label: _busy
                          ? tx('Saving…')
                          : _editing
                              ? tx('Save changes')
                              : (_published ? tx('Publish listing') : tx('Save draft')),
                      icon: _editing ? Icons.check : (_published ? Icons.publish : Icons.save_outlined),
                      loading: _busy,
                      onPressed: _save,
                    ),
                  ]),
                ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 10, top: 4), child: Text(text.toUpperCase(), style: T.label.copyWith(color: K.crimson)));
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)));
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 42,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: on ? K.selectSoft : K.surface,
              borderRadius: K.r12,
              border: Border.all(color: on ? K.crimson : K.line2, width: 1.5),
            ),
            child: Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? K.crimsonDark : K.ink)),
          ),
        ),
      );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.bytes, required this.cover, required this.onRemove, this.onMakeCover});
  final Uint8List bytes;
  final bool cover;
  final VoidCallback onRemove;
  final VoidCallback? onMakeCover;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onMakeCover,
        child: SizedBox(
          width: 104,
          height: 104,
          child: Stack(children: [
            Positioned.fill(
              child: ClipRRect(borderRadius: K.r14, child: Image.memory(bytes, fit: BoxFit.cover)),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(color: Color(0xCC2A1E17), shape: BoxShape.circle),
                  child: const Icon(Icons.close, color: K.white, size: 16),
                ),
              ),
            ),
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: cover ? K.crimson : const Color(0xCC2A1E17),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(cover ? tx('Cover') : tx('Tap: cover'),
                    style: const TextStyle(color: K.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
              ),
            ),
          ]),
        ),
      );
}
