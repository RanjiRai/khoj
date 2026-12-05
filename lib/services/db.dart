import 'dart:convert';
import 'dart:typed_data';

import '../core/api.dart';
import '../models/models.dart';

/// Reads and writes for the buyer app and supplier portal, through the Khoj API server.
/// The server only returns what the signed-in user is allowed to see
/// (buyers: published, visible listings; suppliers: all of their own).
class Db {
  Db._();
  static final instance = Db._();

  static const _fast = Duration(seconds: 4);

  static List<Listing> _listings(Object? j) => jsonList(j, Listing.fromJson);
  static List<Enquiry> _enquiries(Object? j) => jsonList(j, Enquiry.fromJson);

  // ---------- categories ----------
  /// Active categories, featured first (sorted by the server).
  Stream<List<MatCategory>> categories() => Api.watch('/api/categories', every: const Duration(seconds: 30))
      .map((j) => jsonList(j, MatCategory.fromJson));

  Stream<MatCategory?> category(String id) =>
      Api.watch('/api/categories/${Uri.encodeComponent(id)}').map((j) => j == null ? null : MatCategory.fromJson(jsonMap(j)));

  // ---------- listings ----------
  Stream<List<Listing>> freshListings({int limit = 12}) => Api.watch('/api/listings?limit=$limit').map(_listings);

  Stream<List<Listing>> listingsByCategory(String categoryId) =>
      Api.watch('/api/listings?category=${Uri.encodeComponent(categoryId)}').map(_listings);

  Stream<List<Listing>> listingsByMaterial(String materialKey) =>
      Api.watch('/api/listings?material=${Uri.encodeComponent(materialKey)}').map(_listings);

  /// Every listing buyers can see (used to count materials per supplier).
  Stream<List<Listing>> visibleListings() => Api.watch('/api/listings', every: const Duration(seconds: 20)).map(_listings);

  Stream<List<Listing>> listingsBySupplier(String supplierId) =>
      Api.watch('/api/listings?supplier=${Uri.encodeComponent(supplierId)}').map(_listings);

  /// Every word must match the start of a word in the name, grade, category, supplier or material.
  Future<List<Listing>> search(String query) async {
    if (query.trim().length < 2) return [];
    return _listings(await Api.get('/api/listings/search?q=${Uri.encodeQueryComponent(query.trim())}'));
  }

  Stream<Listing?> listing(String id) =>
      Api.watch('/api/listings/${Uri.encodeComponent(id)}').map((j) => j == null ? null : Listing.fromJson(jsonMap(j)));

  // ---------- suppliers ----------
  Stream<Supplier?> supplier(String id) =>
      Api.watch('/api/suppliers/${Uri.encodeComponent(id)}').map((j) => j == null ? null : Supplier.fromJson(jsonMap(j)));

  /// Suppliers buyers can browse (not suspended).
  Stream<List<Supplier>> suppliers() =>
      Api.watch('/api/suppliers', every: const Duration(seconds: 20)).map((j) => jsonList(j, Supplier.fromJson));

  // ---------- enquiries ----------
  /// Sends an enquiry. The server fills in the buyer and listing details and tells the supplier.
  Future<String> createEnquiry({
    required AppUser buyer,
    required Listing listing,
    required double quantity,
    required String unit,
    required String message,
    required bool sharePhone,
    String? neededBy,
  }) async {
    final j = await Api.post('/api/enquiries', {
      'listingId': listing.id,
      'quantity': quantity,
      'unit': unit,
      'message': message.trim(),
      'sharePhone': sharePhone,
      'neededBy': neededBy,
    });
    return jsonStr(jsonMap(j)['id']);
  }

  /// The signed-in buyer's enquiries, newest first. ([uid] is kept for the screens; the server uses the login.)
  Stream<List<Enquiry>> myEnquiries(String uid) => Api.watch('/api/me/enquiries', every: _fast).map(_enquiries);

  // ---------- supplier portal ----------
  /// Every listing of the signed-in supplier — drafts and hidden ones included.
  Stream<List<Listing>> supplierListings(String supplierId) => Api.watch('/api/my/listings').map(_listings);

  /// Enquiries sent to the signed-in supplier, newest first.
  Stream<List<Enquiry>> supplierEnquiries(String supplierId) =>
      Api.watch('/api/my/supplier/enquiries', every: _fast).map(_enquiries);

  /// Saves a listing and (when [photos] is not null) its photos together. Returns the listing id.
  Future<String> saveListing({
    String? id,
    required Supplier supplier,
    required String categoryId,
    required String categoryName,
    required String name,
    required String grade,
    required String unit,
    required double? price,
    required double? priceMax,
    required Stock stock,
    required String minOrder,
    required String image,
    required String description,
    required Map<String, String> specs,
    required bool published,
    List<Uint8List>? photos, // null = photos not changed
    int oldPhotoCount = 0,
    int oldPhotoVersion = 0,
  }) async {
    final body = <String, Object?>{
      'categoryId': categoryId,
      'name': name.trim(),
      'grade': grade.trim(),
      'unit': unit,
      'price': price,
      'priceMax': priceMax,
      'stock': stockKey(stock),
      'minOrder': minOrder.trim(),
      'image': image,
      'description': description.trim(),
      'specs': specs,
      'published': published,
      if (photos != null) 'photos': photos.map(base64Encode).toList(),
    };
    final j = id == null
        ? await Api.post('/api/my/listings', body)
        : await Api.put('/api/my/listings/${Uri.encodeComponent(id)}', body);
    return jsonStr(jsonMap(j)['id']);
  }

  /// Quick change from the listings list.
  Future<void> setListingStock(String id, Stock stock) =>
      Api.patch('/api/my/listings/${Uri.encodeComponent(id)}', {'stock': stockKey(stock)});

  Future<void> setListingPublished(String id, bool published) =>
      Api.patch('/api/my/listings/${Uri.encodeComponent(id)}', {'published': published});

  /// Deletes the listing; its photos are removed with it.
  Future<void> deleteListing(String id, {int photoCount = 0}) => Api.delete('/api/my/listings/${Uri.encodeComponent(id)}');

  // ---------- supplier documents (private: owner + admin only) ----------
  /// Downloads the supplier's document photos: key -> bytes.
  Future<Map<String, Uint8List>> supplierDocuments(String supplierId) async {
    final m = jsonMap(await Api.get('/api/suppliers/${Uri.encodeComponent(supplierId)}/documents'));
    return {
      for (final e in m.entries)
        if (e.value is String) e.key: base64Decode(e.value as String),
    };
  }

  /// Adds or replaces document photos.
  Future<void> saveSupplierDocuments(String supplierId, Map<String, Uint8List> files) =>
      Api.put('/api/my/supplier/documents', files.map((k, v) => MapEntry(k, base64Encode(v))));

  /// Saves (or with null bytes removes) the supplier's logo / cover photo.
  /// The server bumps the version number so every phone loads the new picture.
  Future<void> saveSupplierMedia(String supplierId, String kind, Uint8List? bytes, {required int nextVersion}) =>
      Api.put('/api/my/supplier/media/$kind', {'bytes': bytes == null ? null : base64Encode(bytes)});

  Stream<Enquiry?> enquiry(String id) => Api.watch('/api/enquiries/${Uri.encodeComponent(id)}', every: _fast)
      .map((j) => j == null ? null : Enquiry.fromJson(jsonMap(j)));

  /// Supplier opened a new enquiry for the first time.
  Future<void> markEnquiryOpened(String id) => Api.post('/api/enquiries/${Uri.encodeComponent(id)}/open');

  /// Supplier's reply (and optional quote). The server tells the buyer.
  Future<void> replyToEnquiry(String id, {required String text, double? quotePrice, int? quoteDays, double? transportCost}) =>
      Api.post('/api/enquiries/${Uri.encodeComponent(id)}/reply', {
        'text': text.trim(),
        'quotePrice': quotePrice,
        'quoteDays': quoteDays,
        'transportCost': transportCost,
      });

  /// Saves the business profile. Listings show the new details straight away
  /// (the server looks them up from the business).
  Future<void> updateSupplierProfile(Supplier s, Map<String, Object?> changes) => Api.patch('/api/my/supplier', changes);

  Future<void> closeEnquiry(String id) => Api.post('/api/enquiries/${Uri.encodeComponent(id)}/close');
}

String stockKey(Stock s) => switch (s) {
      Stock.inStock => 'in',
      Stock.low => 'low',
      Stock.out => 'out',
    };

/// "TMT Steel Rod 12mm" -> "tmt-steel-rod-12mm" — listings with the same name are grouped
/// together on the buyer's "Suppliers for this material" page. (The server uses the same rule.)
String materialKeyOf(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9ऀ-ॿ]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');
