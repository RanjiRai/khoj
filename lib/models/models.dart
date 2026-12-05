import '../core/api.dart';
import '../core/geo.dart';

DateTime? _date(Object? v) => jsonDate(v);
double? _num(Object? v) => v is num ? v.toDouble() : null;
String _str(Object? v, [String fallback = '']) => v is String ? v : fallback;

/// Turns 'materials/rebar' into 'assets/images/materials/rebar.jpg'.
String assetFor(String? key, {String fallback = 'categories/construction'}) =>
    'assets/images/${(key == null || key.isEmpty) ? fallback : key}.jpg';

enum Role { buyer, supplier, admin }

Role roleFrom(String? v) => switch (v) {
      'supplier' => Role.supplier,
      'admin' => Role.admin,
      _ => Role.buyer,
    };

class AppUser {
  final String uid;
  final String name;
  final String email;
  final Role role;
  final String phone;
  final String city;
  final String area;
  final String? supplierId;
  final String lang;
  final DateTime? createdAt;
  /// Bumped each time the user uploads a new profile photo (0 = none).
  final int photoVersion;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.phone = '',
    this.city = '',
    this.area = '',
    this.supplierId,
    this.lang = 'en',
    this.createdAt,
    this.photoVersion = 0,
  });

  factory AppUser.fromJson(Map<String, dynamic> m) {
    return AppUser(
      uid: _str(m['uid']),
      name: _str(m['name'], 'Khoj user'),
      email: _str(m['email']),
      role: roleFrom(m['role'] as String?),
      phone: _str(m['phone']),
      city: _str(m['city']),
      area: _str(m['area']),
      supplierId: m['supplierId'] as String?,
      lang: _str(m['lang'], 'en'),
      createdAt: _date(m['createdAt']),
      photoVersion: (m['photoVersion'] as num?)?.toInt() ?? 0,
    );
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'K';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }
}

class MatCategory {
  final String id;
  final String nameEn;
  final String nameNe;
  final String image;
  final int order;
  final int listingCount;

  /// Shown first on the buyer's home ("featured").
  final bool featured;

  /// Inactive categories are hidden from buyers.
  final bool active;

  const MatCategory({
    required this.id,
    required this.nameEn,
    required this.nameNe,
    required this.image,
    this.order = 0,
    this.listingCount = 0,
    this.featured = false,
    this.active = true,
  });

  factory MatCategory.fromJson(Map<String, dynamic> m) {
    final id = _str(m['id']);
    return MatCategory(
      id: id,
      nameEn: _str(m['nameEn'], id),
      nameNe: _str(m['nameNe'], _str(m['nameEn'], id)),
      image: _str(m['image'], 'categories/${id}'),
      order: (m['order'] as num?)?.toInt() ?? 0,
      listingCount: (m['listingCount'] as num?)?.toInt() ?? 0,
      featured: m['featured'] == true,
      active: m['active'] != false,
    );
  }

  String name(bool nepali) => nepali ? nameNe : nameEn;
}

enum Stock { inStock, low, out }

Stock stockFrom(String? v) => switch (v) {
      'low' => Stock.low,
      'out' => Stock.out,
      _ => Stock.inStock,
    };

class Listing {
  final String id;
  final String supplierId;
  final String supplierName;
  final String supplierInitials;
  final String supplierArea;
  final String supplierCity;
  final String supplierPhone;
  final GeoPoint2? supplierGeo;
  final bool supplierVerified;
  final String categoryId;
  final String materialKey;
  final String name;
  final String grade;
  final String unit;
  final double? price;
  final double? priceMax;
  final Stock stock;
  final String minOrder;
  final String image;
  final String description;
  final Map<String, String> specs;
  final DateTime? updatedAt;
  final bool published;
  final bool hidden;
  final String? hiddenReason;

  /// Own photos saved under listings/{id}/photos/0..2 (0 = cover).
  final int photoCount;

  /// Goes up each time the photos change, so phones re-download them.
  final int photoVersion;

  const Listing({
    required this.id,
    required this.supplierId,
    required this.supplierName,
    required this.supplierInitials,
    required this.supplierArea,
    required this.supplierCity,
    required this.supplierPhone,
    required this.supplierGeo,
    required this.supplierVerified,
    required this.categoryId,
    required this.materialKey,
    required this.name,
    required this.grade,
    required this.unit,
    required this.price,
    required this.priceMax,
    required this.stock,
    required this.minOrder,
    required this.image,
    required this.description,
    required this.specs,
    required this.updatedAt,
    this.published = true,
    this.hidden = false,
    this.hiddenReason,
    this.photoCount = 0,
    this.photoVersion = 0,
  });

  factory Listing.fromJson(Map<String, dynamic> m) {
    final id = _str(m['id']);
    final specs = <String, String>{};
    final rawSpecs = m['specs'];
    if (rawSpecs is Map) {
      rawSpecs.forEach((k, v) => specs['$k'] = '$v');
    }
    return Listing(
      id: id,
      supplierId: _str(m['supplierId']),
      supplierName: _str(m['supplierName'], 'Supplier'),
      supplierInitials: _str(m['supplierInitials'], 'S'),
      supplierArea: _str(m['supplierArea']),
      supplierCity: _str(m['supplierCity']),
      supplierPhone: _str(m['supplierPhone']),
      supplierGeo: GeoPoint2.fromMap(m['supplierGeo']),
      supplierVerified: m['supplierVerified'] == true,
      categoryId: _str(m['categoryId']),
      materialKey: _str(m['materialKey']),
      name: _str(m['name'], 'Material'),
      grade: _str(m['grade']),
      unit: _str(m['unit'], 'unit'),
      price: _num(m['price']),
      priceMax: _num(m['priceMax']),
      stock: stockFrom(m['stock'] as String?),
      minOrder: _str(m['minOrder']),
      image: _str(m['image'], 'categories/${_str(m['categoryId'], 'construction')}'),
      description: _str(m['description']),
      specs: specs,
      updatedAt: _date(m['updatedAt']),
      published: m['published'] != false,
      hidden: m['hidden'] == true,
      hiddenReason: m['hiddenReason'] as String?,
      photoCount: (m['photoCount'] as num?)?.toInt() ?? 0,
      photoVersion: (m['photoVersion'] as num?)?.toInt() ?? 0,
    );
  }

  /// Buyers can see it: published by the supplier and not hidden by an admin.
  bool get isLive => published && !hidden;

  bool get priceOnRequest => price == null;

  String get supplierPlace => [supplierArea, supplierCity].where((e) => e.isNotEmpty).join(', ');

  double? distanceFrom(GeoPoint2? from) =>
      (from == null || supplierGeo == null) ? null : distanceKm(from, supplierGeo!);
}

class Supplier {
  final String id;
  final String name;
  final String initials;
  final String contactPerson;
  final String businessPhone;
  final String email;
  final String area;
  final String city;
  final GeoPoint2? geo;
  final String type;
  final List<String> categories;
  final String verification; // pending | verified | suspended
  final double rating;
  final int reviews;
  final String replyTime;
  final int since;
  final String? cover;
  /// Bumped each time the supplier uploads a new logo / cover (0 = none).
  final int logoVersion;
  final int coverVersion;
  final String about;
  final String? ownerUid;
  final String address;
  final String panVat;
  final String regNo;
  final DateTime? createdAt;

  /// Which verification documents are on file: 'registration', 'panVat', 'other'.
  final List<String> documents;

  const Supplier({
    required this.id,
    required this.name,
    required this.initials,
    required this.contactPerson,
    required this.businessPhone,
    required this.email,
    required this.area,
    required this.city,
    required this.geo,
    required this.type,
    required this.categories,
    required this.verification,
    required this.rating,
    required this.reviews,
    required this.replyTime,
    required this.since,
    required this.cover,
    required this.about,
    required this.ownerUid,
    this.address = '',
    this.panVat = '',
    this.regNo = '',
    this.createdAt,
    this.documents = const [],
    this.logoVersion = 0,
    this.coverVersion = 0,
  });

  factory Supplier.fromJson(Map<String, dynamic> m) {
    final id = _str(m['id']);
    return Supplier(
      id: id,
      name: _str(m['name'], 'Supplier'),
      initials: _str(m['initials'], 'S'),
      contactPerson: _str(m['contactPerson']),
      businessPhone: _str(m['businessPhone']),
      email: _str(m['email']),
      area: _str(m['area']),
      city: _str(m['city']),
      geo: GeoPoint2.fromMap(m['geo']),
      type: _str(m['type']),
      categories: (m['categories'] as List?)?.whereType<String>().toList() ?? const [],
      verification: _str(m['verification'], 'pending'),
      // Real buyer reviews only (written with the review, checked by security rules).
      reviews: (m['reviewCount'] as num?)?.toInt() ?? 0,
      rating: ((m['reviewCount'] as num?)?.toInt() ?? 0) == 0
          ? 0
          : ((m['ratingSum'] as num?)?.toDouble() ?? 0) / (m['reviewCount'] as num).toDouble(),
      replyTime: _str(m['replyTime'], '—'),
      since: (m['since'] as num?)?.toInt() ?? DateTime.now().year,
      cover: m['cover'] as String?,
      about: _str(m['about']),
      ownerUid: m['ownerUid'] as String?,
      address: _str(m['address']),
      panVat: _str(m['panVat']),
      regNo: _str(m['regNo']),
      createdAt: _date(m['createdAt']),
      documents: (m['documents'] as List?)?.whereType<String>().toList() ?? const [],
      logoVersion: (m['logoVersion'] as num?)?.toInt() ?? 0,
      coverVersion: (m['coverVersion'] as num?)?.toInt() ?? 0,
    );
  }

  /// "★ 4.5" or "New" when nobody has reviewed yet.
  String get ratingText => reviews == 0 ? 'New' : '★ ${rating.toStringAsFixed(1)}';

  bool get isVerified => verification == 'verified';
  String get place => [area, city].where((e) => e.isNotEmpty).join(', ');
}

enum EnquiryStatus { sent, opened, replied, closed }

EnquiryStatus statusFrom(String? v) => switch (v) {
      'opened' => EnquiryStatus.opened,
      'replied' => EnquiryStatus.replied,
      'closed' => EnquiryStatus.closed,
      _ => EnquiryStatus.sent,
    };

class Enquiry {
  final String id;
  final String buyerUid;
  final String buyerName;
  final String supplierId;
  final String supplierName;
  final String listingId;
  final String listingName;
  final String listingImage;
  final double quantity;
  final String unit;
  final String message;
  final bool sharePhone;
  final EnquiryStatus status;
  final DateTime? createdAt;
  final DateTime? openedAt;
  final DateTime? repliedAt;
  final DateTime? updatedAt;
  final String? lastReply;
  final double? quotePrice;
  final String buyerPhone;
  final String buyerEmail;
  final String? neededBy;
  /// Quote details from the supplier: delivery time in days and transport cost (NPR).
  final int? quoteDays;
  final double? transportCost;
  /// True when the buyer accepted the quote (and closed the enquiry).
  final bool accepted;

  const Enquiry({
    required this.id,
    required this.buyerUid,
    required this.buyerName,
    required this.supplierId,
    required this.supplierName,
    required this.listingId,
    required this.listingName,
    required this.listingImage,
    required this.quantity,
    required this.unit,
    required this.message,
    required this.sharePhone,
    required this.status,
    required this.createdAt,
    required this.openedAt,
    required this.repliedAt,
    required this.updatedAt,
    required this.lastReply,
    required this.quotePrice,
    this.buyerPhone = '',
    this.buyerEmail = '',
    this.neededBy,
    this.quoteDays,
    this.transportCost,
    this.accepted = false,
  });

  factory Enquiry.fromJson(Map<String, dynamic> m) {
    final id = _str(m['id']);
    return Enquiry(
      id: id,
      buyerUid: _str(m['buyerUid']),
      buyerName: _str(m['buyerName']),
      supplierId: _str(m['supplierId']),
      supplierName: _str(m['supplierName'], 'Supplier'),
      listingId: _str(m['listingId']),
      listingName: _str(m['listingName'], 'Material'),
      listingImage: _str(m['listingImage'], 'categories/construction'),
      quantity: _num(m['quantity']) ?? 0,
      unit: _str(m['unit']),
      message: _str(m['message']),
      sharePhone: m['sharePhone'] == true,
      status: statusFrom(m['status'] as String?),
      createdAt: _date(m['createdAt']),
      openedAt: _date(m['openedAt']),
      repliedAt: _date(m['repliedAt']),
      updatedAt: _date(m['updatedAt']),
      lastReply: m['lastReply'] as String?,
      quotePrice: _num(m['quotePrice']),
      buyerPhone: _str(m['buyerPhone']),
      buyerEmail: _str(m['buyerEmail']),
      neededBy: m['neededBy'] as String?,
      quoteDays: (m['quoteDays'] as num?)?.toInt(),
      transportCost: _num(m['transportCost']),
      accepted: m['accepted'] == true,
    );
  }
}
