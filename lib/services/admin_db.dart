import '../core/api.dart';
import '../models/models.dart';

/// One entry in a supplier's private review history (admins only).
class ReviewEntry {
  const ReviewEntry({required this.at, required this.by, required this.action, required this.note});
  final DateTime? at;
  final String by;
  final String action;
  final String note;

  factory ReviewEntry.fromJson(Map<String, dynamic> m) {
    return ReviewEntry(
      at: jsonDate(m['at']),
      by: (m['by'] as String?) ?? 'Admin',
      action: (m['action'] as String?) ?? '',
      note: (m['note'] as String?) ?? '',
    );
  }
}

/// Numbers for the admin dashboard.
class AdminCounts {
  const AdminCounts({
    required this.buyers,
    required this.suppliers,
    required this.pendingSuppliers,
    required this.liveListings,
    required this.hiddenListings,
    required this.openEnquiries,
    required this.categories,
    required this.newEnquiries,
    required this.allListings,
  });
  final int newEnquiries;
  final int allListings;
  final int buyers;
  final int suppliers;
  final int pendingSuppliers;
  final int liveListings;
  final int hiddenListings;
  final int openEnquiries;
  final int categories;
}

/// Reads and writes used only by the admin portal. The server allows these for role == 'admin' only.
class AdminDb {
  AdminDb._();
  static final instance = AdminDb._();

  static String _e(String s) => Uri.encodeComponent(s);
  static List<Enquiry> _enquiries(Object? j) => jsonList(j, Enquiry.fromJson);
  static List<Listing> _listings(Object? j) => jsonList(j, Listing.fromJson);

  Future<AdminCounts> counts() async {
    final m = jsonMap(await Api.get('/api/admin/counts'));
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    return AdminCounts(
      buyers: n('buyers'),
      suppliers: n('suppliers'),
      pendingSuppliers: n('pendingSuppliers'),
      liveListings: n('liveListings'),
      hiddenListings: n('hiddenListings'),
      openEnquiries: n('openEnquiries'),
      categories: n('categories'),
      newEnquiries: n('newEnquiries'),
      allListings: n('allListings'),
    );
  }

  /// New (unopened) enquiries, for the gold badge in the menu.
  Stream<int> newEnquiryCount() => Api.watch('/api/admin/counts', every: const Duration(seconds: 15))
      .map((j) => (jsonMap(j)['newEnquiries'] as num?)?.toInt() ?? 0);

  /// Every supplier, including pending and suspended ones (sorted by name).
  Stream<List<Supplier>> allSuppliers() => Api.watch('/api/admin/suppliers').map((j) => jsonList(j, Supplier.fromJson));

  /// Every listing of one supplier (admins see hidden and unpublished ones too).
  Stream<List<Listing>> listingsOf(String supplierId) => Api.watch('/api/admin/listings?supplier=${_e(supplierId)}').map(_listings);

  Stream<List<Enquiry>> recentEnquiries({int limit = 6}) => Api.watch('/api/admin/enquiries?limit=$limit').map(_enquiries);

  /// Enquiries created since [from] (for charts). Rounded to the day so the request can be shared.
  Stream<List<Enquiry>> enquiriesSince(DateTime from) {
    final day = DateTime(from.year, from.month, from.day).toUtc().toIso8601String();
    return Api.watch('/api/admin/enquiries?since=${Uri.encodeQueryComponent(day)}&limit=5000').map((j) =>
        _enquiries(j).where((e) => e.createdAt == null || !e.createdAt!.isBefore(from)).toList());
  }

  Stream<List<ReviewEntry>> reviewHistory(String supplierId) =>
      Api.watch('/api/admin/suppliers/${_e(supplierId)}/log').map((j) => jsonList(j, ReviewEntry.fromJson));

  /// Changes a supplier's verification. The server keeps their listings in step
  /// (suspended -> all hidden; leaving suspended -> un-hides only those), writes the
  /// history entry and tells the supplier.
  Future<void> setVerification({
    required Supplier supplier,
    required String status,
    required String note,
    required String adminName,
  }) =>
      Api.post('/api/admin/suppliers/${_e(supplier.id)}/verification', {'status': status, 'note': note.trim()});

  // ---------- materials (listings) moderation ----------
  /// Every listing, including unpublished and hidden ones (newest first).
  Stream<List<Listing>> allListings() => Api.watch('/api/admin/listings').map(_listings);

  /// Hides a listing from buyers. The supplier sees "Hidden by admin" with the reason (and is notified).
  Future<void> hideListing(String id, {required String reason, required String adminName}) =>
      Api.post('/api/admin/listings/${_e(id)}/hide', {'reason': reason.trim()});

  Future<void> restoreListing(String id) => Api.post('/api/admin/listings/${_e(id)}/restore');

  // ---------- categories ----------
  /// All categories (also inactive ones), in display order.
  Stream<List<MatCategory>> allCategories() => Api.watch('/api/admin/categories').map((j) => jsonList(j, MatCategory.fromJson));

  /// Creates ([id] == null) or updates a category. New ids come from the English name.
  Future<void> saveCategory({
    String? id,
    required String nameEn,
    required String nameNe,
    required String image,
    required bool featured,
    required bool active,
    required int order,
  }) async {
    final body = {
      'nameEn': nameEn.trim(),
      'nameNe': nameNe.trim(),
      'image': image,
      'featured': featured,
      'active': active,
      'order': order,
    };
    if (id != null) {
      await Api.put('/api/admin/categories/${_e(id)}', body);
    } else {
      await Api.post('/api/admin/categories', body);
    }
  }

  Future<void> deleteCategory(String id) => Api.delete('/api/admin/categories/${_e(id)}');

  // ---------- users & enquiries ----------
  /// Every user, newest first.
  Stream<List<AppUser>> allUsers() => Api.watch('/api/admin/users').map((j) => jsonList(j, AppUser.fromJson));

  /// Newest 500 enquiries.
  Stream<List<Enquiry>> allEnquiries() => Api.watch('/api/admin/enquiries').map(_enquiries);

  /// Enquiries one buyer has sent (for the user details panel).
  Future<int> enquiryCountForBuyer(String uid) async =>
      (jsonMap(await Api.get('/api/admin/users/${_e(uid)}/enquiry-count'))['count'] as num?)?.toInt() ?? 0;

  Future<void> closeEnquiry(String id) => Api.post('/api/enquiries/${_e(id)}/close');

  /// Removes spam or abusive enquiries.
  Future<void> deleteEnquiry(String id) => Api.delete('/api/admin/enquiries/${_e(id)}');

  /// Adds a private note without changing the status.
  Future<void> addNote(String supplierId, String note, String adminName) =>
      Api.post('/api/admin/suppliers/${_e(supplierId)}/notes', {'note': note.trim()});
}
