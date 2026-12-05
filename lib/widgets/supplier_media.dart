import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../core/tx.dart';
import '../models/models.dart';
import '../services/db.dart';
import 'common.dart';

/// A supplier's own logo and cover photo, loaded from the Khoj server
/// (GET /api/suppliers/{id}/media/{logo|cover}). Kept in memory so lists don't download them again.
class SupplierMedia {
  SupplierMedia._();

  static final _cache = <String, Uint8List?>{};
  static final _pending = <String, Future<Uint8List?>>{};

  static int versionOf(Supplier s, String kind) => kind == 'logo' ? s.logoVersion : s.coverVersion;
  static String _key(Supplier s, String kind) => '${s.id}/$kind@${versionOf(s, kind)}';

  static Uint8List? cached(Supplier s, String kind) => _cache[_key(s, kind)];

  static Future<Uint8List?> load(Supplier s, String kind) {
    final key = _key(s, kind);
    if (_cache.containsKey(key)) return Future.value(_cache[key]);
    return _pending[key] ??= Api.bytes('/api/suppliers/${Uri.encodeComponent(s.id)}/media/$kind').then((bytes) {
      _cache[key] = bytes;
      _pending.remove(key);
      return bytes;
    }).catchError((Object _) {
      _pending.remove(key);
      return null;
    });
  }

  /// Puts a just-uploaded photo straight into the cache, so it shows without a download.
  static void remember(String supplierId, String kind, int version, Uint8List bytes) =>
      _cache['$supplierId/$kind@$version'] = bytes;
}

/// Gives [builder] the supplier's photo bytes for [kind] (null while loading or when there is none).
class _MediaBuilder extends StatefulWidget {
  const _MediaBuilder({required this.supplier, required this.kind, required this.builder});
  final Supplier supplier;
  final String kind;
  final Widget Function(Uint8List? bytes) builder;

  @override
  State<_MediaBuilder> createState() => _MediaBuilderState();
}

class _MediaBuilderState extends State<_MediaBuilder> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_MediaBuilder old) {
    super.didUpdateWidget(old);
    if (old.supplier.id != widget.supplier.id ||
        SupplierMedia.versionOf(old.supplier, widget.kind) != SupplierMedia.versionOf(widget.supplier, widget.kind)) {
      _load();
    }
  }

  void _load() {
    final s = widget.supplier;
    if (SupplierMedia.versionOf(s, widget.kind) <= 0) {
      _bytes = null;
      return;
    }
    _bytes = SupplierMedia.cached(s, widget.kind);
    if (_bytes != null) return;
    SupplierMedia.load(s, widget.kind).then((b) {
      if (mounted && widget.supplier.id == s.id) setState(() => _bytes = b);
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(_bytes);
}

/// The supplier's logo when they uploaded one, otherwise their coloured initials.
class SupplierLogo extends StatelessWidget {
  const SupplierLogo(this.supplier, {super.key, this.size = 48});
  final Supplier supplier;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (supplier.logoVersion <= 0) return SupplierAvatar(supplier.initials, size: size);
    return _MediaBuilder(
      supplier: supplier,
      kind: 'logo',
      builder: (b) => b == null
          ? SupplierAvatar(supplier.initials, size: size)
          : ClipRRect(
              borderRadius: BorderRadius.circular(size * 0.28),
              child: Image.memory(b, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true),
            ),
    );
  }
}

/// Gives [builder] the cover to draw: the supplier's own photo, else the built-in sample picture, else null.
class SupplierCover extends StatelessWidget {
  const SupplierCover(this.supplier, {super.key, required this.builder});
  final Supplier supplier;
  final Widget Function(ImageProvider? image) builder;

  @override
  Widget build(BuildContext context) {
    final fallback = supplier.cover == null ? null : AssetImage(assetFor(supplier.cover)) as ImageProvider;
    if (supplier.coverVersion <= 0) return builder(fallback);
    return _MediaBuilder(
      supplier: supplier,
      kind: 'cover',
      builder: (b) => builder(b == null ? fallback : MemoryImage(b)),
    );
  }
}

/// Lets the supplier take or choose a logo / cover photo, made small enough for the free plan.
Future<Uint8List?> pickBusinessPhoto(BuildContext context, {required bool cover, String? hint, int maxBytes = 600000}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: K.cream,
    showDragHandle: true,
    builder: (s) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
              hint ??
                  (cover
                      ? tx('A wide photo of your shop, warehouse or stock works best.')
                      : tx('A square logo or shop sign works best.')),
              style: T.small),
        ),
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
  if (source == null) return null;
  final max = cover ? 1400.0 : 600.0;
  try {
    final file = await ImagePicker().pickImage(source: source, maxWidth: max, maxHeight: max, imageQuality: cover ? 70 : 80);
    if (file == null) return null;
    var bytes = await file.readAsBytes();
    if (bytes.length > maxBytes) {
      final again = await ImagePicker().pickImage(source: source, maxWidth: max * 0.7, maxHeight: max * 0.7, imageQuality: 55);
      if (again == null) return null;
      bytes = await again.readAsBytes();
    }
    if (bytes.length > maxBytes) {
      if (context.mounted) context.toast(tx('This photo is too large. Please choose a smaller one.'), error: true);
      return null;
    }
    return bytes;
  } catch (e) {
    debugPrint('pickBusinessPhoto: $e');
    if (context.mounted) context.toast(tx('Could not open the camera or gallery.'), error: true);
    return null;
  }
}

/// Business tab card: cover photo with the logo on top, with change / remove buttons.
class BusinessPhotosCard extends StatefulWidget {
  const BusinessPhotosCard(this.supplier, {super.key});
  final Supplier supplier;

  @override
  State<BusinessPhotosCard> createState() => _BusinessPhotosCardState();
}

class _BusinessPhotosCardState extends State<BusinessPhotosCard> {
  String? _busy; // 'logo' | 'cover' while saving

  Future<void> _change(String kind) async {
    final bytes = await pickBusinessPhoto(context, cover: kind == 'cover');
    if (bytes == null || !mounted) return;
    await _save(kind, bytes);
  }

  Future<void> _save(String kind, Uint8List? bytes) async {
    setState(() => _busy = kind);
    try {
      final s = widget.supplier;
      final next = SupplierMedia.versionOf(s, kind) + 1;
      if (bytes != null) SupplierMedia.remember(s.id, kind, next, bytes);
      await Db.instance.saveSupplierMedia(s.id, kind, bytes, nextVersion: next);
      if (mounted) {
        context.toast(bytes == null
            ? tx('Photo removed')
            : kind == 'logo'
                ? tx('Logo updated')
                : tx('Cover photo updated'));
      }
    } catch (e) {
      if (mounted) context.toast(firestoreError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _menu(String kind) async {
    final has = SupplierMedia.versionOf(widget.supplier, kind) > 0;
    if (!has) return _change(kind);
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: K.cream,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Icon(Icons.image_outlined, color: K.crimson),
            title: Text(kind == 'logo' ? tx('Change logo') : tx('Change cover photo'), style: T.h3),
            onTap: () => Navigator.pop(s, 'change'),
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: K.error),
            title: Text(tx('Remove photo'), style: T.h3.copyWith(color: K.error)),
            onTap: () => Navigator.pop(s, 'remove'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (choice == 'change') await _change(kind);
    if (choice == 'remove') await _save(kind, null);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.supplier;
    Widget spinner() => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: K.white));
    return KCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 170,
          child: Stack(clipBehavior: Clip.none, children: [
            // cover
            Positioned.fill(
              bottom: 40,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                child: SupplierCover(s,
                    builder: (img) => Container(
                          decoration: BoxDecoration(
                            color: K.inkBg,
                            image: img == null ? null : DecorationImage(image: img, fit: BoxFit.cover),
                          ),
                          alignment: Alignment.center,
                          child: img == null
                              ? Text(tx('No cover photo yet'), style: const TextStyle(color: Color(0xFFD9CBBE), fontWeight: FontWeight.w700))
                              : null,
                        )),
              ),
            ),
            Positioned(
              right: 10,
              top: 10,
              child: FilledButton.icon(
                onPressed: _busy != null ? null : () => _menu('cover'),
                icon: _busy == 'cover' ? spinner() : const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(tx('Cover photo')),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xCC2A1E17),
                  foregroundColor: K.white,
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(borderRadius: K.r12),
                ),
              ),
            ),
            // logo
            Positioned(
              left: 14,
              bottom: 0,
              child: Semantics(
                button: true,
                label: tx('Change logo'),
                child: GestureDetector(
                  onTap: _busy != null ? null : () => _menu('logo'),
                  child: Stack(clipBehavior: Clip.none, children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(color: K.surface, borderRadius: BorderRadius.circular(24)),
                      child: SupplierLogo(s, size: 76),
                    ),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(color: K.crimson, shape: BoxShape.circle, border: Border.all(color: K.surface, width: 2)),
                        alignment: Alignment.center,
                        child: _busy == 'logo' ? spinner() : const Icon(Icons.photo_camera_outlined, size: 16, color: K.white),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Text(tx('Buyers see your logo and cover photo on your supplier page and in Find suppliers.'), style: T.small),
        ),
      ]),
    );
  }
}
