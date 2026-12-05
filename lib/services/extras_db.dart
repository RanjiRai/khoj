import '../core/api.dart';

/// One in-app notification (users/{uid}/notifications/{id}).
/// Which notification groups the user switched off (Settings → Notification preferences).
class NotifPrefs {
  NotifPrefs._();
  static Set<String> muted = {};

  /// enquiries: new enquiry, replies, messages, accepted quotes · reviews · account: verification & listings.
  static String groupOf(String type) => switch (type) {
        'enquiry' || 'reply' || 'message' || 'accepted' => 'enquiries',
        'review' => 'reviews',
        _ => 'account',
      };

  static bool shows(String type) => !muted.contains(groupOf(type));
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.link,
    required this.read,
    required this.createdAt,
  });
  final String id;
  final String type; // enquiry · reply · verified · suspended · pending · hidden · restored
  final String title;
  final String body;
  final String link;
  final bool read;
  final DateTime? createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> m) {
    return AppNotification(
      id: jsonStr(m['id']),
      type: (m['type'] as String?) ?? '',
      title: (m['title'] as String?) ?? '',
      body: (m['body'] as String?) ?? '',
      link: (m['link'] as String?) ?? '',
      read: m['read'] == true,
      createdAt: jsonDate(m['createdAt']),
    );
  }
}

/// A buyer's review of a supplier (suppliers/{sid}/reviews/{buyerUid}).
class Review {
  const Review({
    required this.buyerUid,
    required this.rating,
    required this.text,
    required this.buyerName,
    required this.listingName,
    required this.enquiryId,
    required this.updatedAt,
  });
  final String buyerUid;
  final int rating;
  final String text;
  final String buyerName;
  final String listingName;
  final String enquiryId;
  final DateTime? updatedAt;

  factory Review.fromJson(Map<String, dynamic> m) {
    return Review(
      buyerUid: jsonStr(m['buyerUid']),
      rating: (m['rating'] as num?)?.toInt() ?? 0,
      text: (m['text'] as String?) ?? '',
      buyerName: (m['buyerName'] as String?) ?? '',
      listingName: (m['listingName'] as String?) ?? '',
      enquiryId: (m['enquiryId'] as String?) ?? '',
      updatedAt: jsonDate(m['updatedAt'] ?? m['createdAt']),
    );
  }
}

/// A saved material or supplier (users/{uid}/saved/{type_refId}).
class SavedItem {
  const SavedItem({required this.type, required this.refId, required this.savedAt});
  final String type; // 'listing' | 'supplier'
  final String refId;
  final DateTime? savedAt;
}

/// Saved items, in-app notifications and reviews, through the Khoj API server.
/// Notifications are now written by the server when something happens.
class ExtrasDb {
  ExtrasDb._();
  static final instance = ExtrasDb._();

  static const _fast = Duration(seconds: 4);
  static String _e(String s) => Uri.encodeComponent(s);

  // ---------------------------------------------------------------- saved
  Stream<List<SavedItem>> _saved(String type) => Api.watch('/api/me/saved?type=${_e(type)}').map((j) => jsonList(
      j,
      (m) => SavedItem(type: type, refId: jsonStr(m['refId']), savedAt: jsonDate(m['savedAt'])),
    ));

  Stream<bool> isSaved(String type, String refId) => _saved(type).map((list) => list.any((x) => x.refId == refId));

  Future<void> setSaved(String type, String refId, bool saved) async {
    final path = '/api/me/saved/${_e(type)}/${_e(refId)}';
    if (saved) {
      await Api.put(path);
    } else {
      await Api.delete(path);
    }
  }

  /// Newest first (sorted by the server).
  Stream<List<SavedItem>> savedItems(String type) => _saved(type);

  // ---------------------------------------------------------------- notifications
  Stream<List<AppNotification>> myNotifications() => Api.watch('/api/me/notifications', every: _fast)
      .map((j) => jsonList(j, AppNotification.fromJson).where((n) => NotifPrefs.shows(n.type)).toList());

  /// Unread count for the 🔔 badge (groups the user switched off are left out).
  Stream<int> unreadCount() => Api.watch('/api/me/notifications/unread', every: _fast).map((j) {
        var n = 0;
        jsonMap(j).forEach((type, count) {
          if (NotifPrefs.shows(type) && count is num) n += count.toInt();
        });
        return n;
      });

  Future<void> markRead(String id) => Api.post('/api/me/notifications/${_e(id)}/read');

  Future<void> markAllRead() => Api.post('/api/me/notifications/read-all');

  Future<void> deleteNotification(String id) => Api.delete('/api/me/notifications/${_e(id)}');

  /// Kept so older screens still compile. The server now sends every notification itself
  /// (new enquiry, quote, message, accepted, review, verification, hidden / restored),
  /// so the app no longer writes them — nobody can send fake notifications.
  Future<void> notify({
    required String? toUid,
    required String type,
    required String title,
    required String body,
    required String link,
  }) async {}

  // ---------------------------------------------------------------- reviews
  Stream<List<Review>> reviewsOf(String supplierId, {int limit = 30}) =>
      Api.watch('/api/suppliers/${_e(supplierId)}/reviews?limit=$limit').map((j) => jsonList(j, Review.fromJson));

  Stream<Review?> myReview(String supplierId) => Api.watch('/api/suppliers/${_e(supplierId)}/reviews/mine')
      .map((j) => j == null ? null : Review.fromJson(jsonMap(j)));

  /// Saves (or updates) the buyer's review. The server checks the enquiry, updates the
  /// supplier's rating and tells the supplier.
  Future<void> saveReview({
    required String supplierId,
    required String enquiryId,
    required String listingName,
    required String buyerName,
    required int rating,
    required String text,
  }) =>
      Api.put('/api/suppliers/${_e(supplierId)}/reviews/mine', {
        'enquiryId': enquiryId,
        'rating': rating,
        'text': text.trim(),
      });

  /// Admin: remove a spam review (the rating is recalculated automatically).
  Future<void> deleteReview(String supplierId, Review r) =>
      Api.delete('/api/suppliers/${_e(supplierId)}/reviews/${_e(r.buyerUid)}');

  /// The login that owns a supplier business.
  Future<String?> ownerOfSupplier(String supplierId) async {
    try {
      final j = await Api.get('/api/suppliers/${_e(supplierId)}', nullIfMissing: true);
      return j == null ? null : jsonMap(j)['ownerUid'] as String?;
    } catch (_) {
      return null;
    }
  }
}
