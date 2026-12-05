import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../models/models.dart';
import 'common.dart';

/// Loads a listing's own photos from the Khoj server (GET /api/listings/{id}/photos/{n}).
/// Photos are kept in memory so scrolling back doesn't download them again.
class ListingPhotos {
  ListingPhotos._();

  static final _cache = <String, Uint8List?>{};
  static final _pending = <String, Future<Uint8List?>>{};

  static String _key(Listing l, int i) => '${l.id}/$i@${l.photoVersion}';

  static Uint8List? cached(Listing l, int i) => _cache[_key(l, i)];

  static Future<Uint8List?> load(Listing l, int i) {
    final key = _key(l, i);
    if (_cache.containsKey(key)) return Future.value(_cache[key]);
    return _pending[key] ??= Api.bytes('/api/listings/${Uri.encodeComponent(l.id)}/photos/$i').then((bytes) {
      _cache[key] = bytes;
      _pending.remove(key);
      return bytes;
    }).catchError((Object _) {
      _pending.remove(key);
      return null;
    });
  }
}

/// A listing's picture: its own photo when it has one, otherwise the built-in picture.
class ListingImage extends StatefulWidget {
  const ListingImage(this.listing, {super.key, this.width, this.height, this.radius = 14, this.index = 0});
  final Listing listing;
  final double? width;
  final double? height;
  final double radius;
  final int index;

  @override
  State<ListingImage> createState() => _ListingImageState();
}

class _ListingImageState extends State<ListingImage> {
  Future<Uint8List?>? _future;

  bool get _hasOwn => widget.listing.photoCount > widget.index;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(ListingImage old) {
    super.didUpdateWidget(old);
    if (old.listing.id != widget.listing.id ||
        old.listing.photoVersion != widget.listing.photoVersion ||
        old.index != widget.index) {
      _start();
    }
  }

  void _start() {
    _future = _hasOwn && ListingPhotos.cached(widget.listing, widget.index) == null
        ? ListingPhotos.load(widget.listing, widget.index)
        : null;
  }

  Widget _fallback() => AssetPhoto(widget.listing.image, width: widget.width, height: widget.height, radius: widget.radius);

  Widget _bytes(Uint8List b) => ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: Image.memory(b, width: widget.width, height: widget.height, fit: BoxFit.cover, gaplessPlayback: true),
      );

  @override
  Widget build(BuildContext context) {
    if (!_hasOwn) return _fallback();
    final now = ListingPhotos.cached(widget.listing, widget.index);
    if (now != null) return _bytes(now);
    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(color: K.chipBg, borderRadius: BorderRadius.circular(widget.radius)),
          );
        }
        final b = snap.data;
        return b == null ? _fallback() : _bytes(b);
      },
    );
  }
}

/// Swipeable photos for the listing page (falls back to one picture).
class ListingGallery extends StatefulWidget {
  const ListingGallery(this.listing, {super.key});
  final Listing listing;

  @override
  State<ListingGallery> createState() => _ListingGalleryState();
}

class _ListingGalleryState extends State<ListingGallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final n = widget.listing.photoCount;
    if (n <= 1) return ListingImage(widget.listing, radius: 0);
    return Stack(fit: StackFit.expand, children: [
      PageView.builder(
        itemCount: n,
        onPageChanged: (i) => setState(() => _page = i),
        itemBuilder: (_, i) => ListingImage(widget.listing, index: i, radius: 0),
      ),
      Positioned(
        bottom: 12,
        left: 0,
        right: 0,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < n; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _page ? 18 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: i == _page ? K.white : const Color(0x99FFFFFF),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ]),
      ),
    ]);
  }
}
