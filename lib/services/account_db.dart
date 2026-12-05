import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';

import '../core/api.dart';
import '../models/models.dart';

/// A saved delivery address .
class Address {
  const Address({
    required this.id,
    required this.label,
    required this.name,
    required this.phone,
    required this.area,
    required this.city,
    required this.landmark,
    required this.isDefault,
  });
  final String id;
  final String label; // Home · Site · Office · Other
  final String name;
  final String phone;
  final String area;
  final String city;
  final String landmark;
  final bool isDefault;

  String get line => [area, city].where((e) => e.isNotEmpty).join(', ');

  factory Address.fromJson(Map<String, dynamic> m) {
    String s(String k) => (m[k] as String?) ?? '';
    return Address(
      id: s('id'),
      label: s('label').isEmpty ? 'Other' : s('label'),
      name: s('name'),
      phone: s('phone'),
      area: s('area'),
      city: s('city'),
      landmark: s('landmark'),
      isDefault: m['isDefault'] == true,
    );
  }
}

/// One message in an enquiry conversation .
class EnquiryMessage {
  const EnquiryMessage({required this.id, required this.fromSupplier, required this.senderName, required this.text, required this.createdAt});
  final String id;
  final bool fromSupplier;
  final String senderName;
  final String text;
  final DateTime? createdAt;

  factory EnquiryMessage.fromJson(Map<String, dynamic> m) {
    return EnquiryMessage(
      id: jsonStr(m['id']),
      fromSupplier: m['from'] == 'supplier',
      senderName: (m['senderName'] as String?) ?? '',
      text: (m['text'] as String?) ?? '',
      createdAt: jsonDate(m['createdAt']),
    );
  }
}

/// Marketplace settings the admin edits . Everyone may read them.
class AppSettings {
  const AppSettings({
    this.marketplaceName = 'Khoj',
    this.supportEmail = 'support@khoj.com.np',
    this.supportPhone = '',
    this.announcement = '',
    this.allowSupplierSignup = true,
    this.requireDocuments = true,
    this.updatedAt,
  });
  final String marketplaceName;
  final String supportEmail;
  final String supportPhone;
  final String announcement;
  final bool allowSupplierSignup;
  final bool requireDocuments;
  final DateTime? updatedAt;

  factory AppSettings.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const AppSettings();
    String s(String k, String def) {
      final v = (m[k] as String?)?.trim() ?? '';
      return v.isEmpty ? def : v;
    }

    return AppSettings(
      marketplaceName: s('marketplaceName', 'Khoj'),
      supportEmail: s('supportEmail', 'support@khoj.com.np'),
      supportPhone: s('supportPhone', ''),
      announcement: (m['announcement'] as String?)?.trim() ?? '',
      allowSupplierSignup: m['allowSupplierSignup'] != false,
      requireDocuments: m['requireDocuments'] != false,
      updatedAt: jsonDate(m['updatedAt']),
    );
  }
}

/// A Contact-support message , read by admins.
class SupportMessage {
  const SupportMessage({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.topic,
    required this.message,
    required this.status,
    required this.createdAt,
  });
  final String id;
  final String name;
  final String email;
  final String phone;
  final String role;
  final String topic;
  final String message;
  final String status; // open · resolved
  final DateTime? createdAt;

  factory SupportMessage.fromJson(Map<String, dynamic> m) {
    String s(String k) => (m[k] as String?) ?? '';
    return SupportMessage(
      id: s('id'),
      name: s('name'),
      email: s('email'),
      phone: s('phone'),
      role: s('role'),
      topic: s('topic'),
      message: s('message'),
      status: s('status').isEmpty ? 'open' : s('status'),
      createdAt: jsonDate(m['createdAt']),
    );
  }
}

/// Account extras: profile photo, addresses, enquiry messages, support, settings, delete account.
class AccountDb {
  AccountDb._();
  static final instance = AccountDb._();

  static const _fast = Duration(seconds: 4);
  static String _e(String s) => Uri.encodeComponent(s);

  // ------------------------------------------------------------ profile photo
  Future<Uint8List?> userPhoto(String uid) => Api.bytes('/api/users/${_e(uid)}/photo');

  /// Saves (or with null removes) the signed-in user's profile photo.
  Future<void> saveUserPhoto(Uint8List? bytes, {required int nextVersion}) =>
      Api.put('/api/me/photo', {'bytes': bytes == null ? null : base64Encode(bytes)});

  // ------------------------------------------------------------ addresses
  /// Default address first, then by label (sorted by the server).
  Stream<List<Address>> addresses() => Api.watch('/api/me/addresses').map((j) => jsonList(j, Address.fromJson));

  /// Adds or updates an address. When [isDefault] is set, every other address loses its default flag.
  Future<void> saveAddress({
    String? id,
    required String label,
    required String name,
    required String phone,
    required String area,
    required String city,
    required String landmark,
    required bool isDefault,
  }) async {
    final body = {
      'label': label,
      'name': name.trim(),
      'phone': phone.trim(),
      'area': area.trim(),
      'city': city,
      'landmark': landmark.trim(),
      'isDefault': isDefault,
    };
    if (id == null) {
      await Api.post('/api/me/addresses', body);
    } else {
      await Api.put('/api/me/addresses/${_e(id)}', body);
    }
  }

  Future<void> deleteAddress(String id) => Api.delete('/api/me/addresses/${_e(id)}');

  // ------------------------------------------------------------ enquiry conversation
  Stream<List<EnquiryMessage>> messages(String enquiryId) =>
      Api.watch('/api/enquiries/${_e(enquiryId)}/messages', every: _fast).map((j) => jsonList(j, EnquiryMessage.fromJson));

  /// Sends a message in the enquiry. The server notifies the other side.
  Future<void> sendMessage(Enquiry e, {required bool fromSupplier, required String senderName, required String text}) =>
      Api.post('/api/enquiries/${_e(e.id)}/messages', {'text': text.trim()});

  /// The buyer accepts the supplier's quote: the enquiry is closed and the supplier is told.
  Future<void> acceptQuote(Enquiry e) => Api.post('/api/enquiries/${_e(e.id)}/accept');

  // ------------------------------------------------------------ support & settings
  Future<void> sendSupport({
    required String name,
    required String email,
    required String phone,
    required String role,
    required String topic,
    required String message,
  }) =>
      Api.post('/api/support', {
        'name': name,
        'email': email,
        'phone': phone,
        'role': role,
        'topic': topic,
        'message': message.trim(),
      });

  /// Admin inbox, newest first.
  Stream<List<SupportMessage>> supportMessages() =>
      Api.watch('/api/admin/support').map((j) => jsonList(j, SupportMessage.fromJson));

  Future<void> setSupportStatus(String id, String status) => Api.patch('/api/admin/support/${_e(id)}', {'status': status});

  /// Marketplace settings — everyone may read them (also before log-in).
  Stream<AppSettings> settings() => Api.watch('/api/settings', every: const Duration(seconds: 30))
      .map((j) => AppSettings.fromMap(j is Map ? Map<String, dynamic>.from(j) : null))
      .handleError((Object _) {});

  Future<void> saveSettings(Map<String, Object?> data) => Api.patch('/api/admin/settings', data);

  // ------------------------------------------------------------ delete account (buyers)
  /// Checks the password (or Google), deletes the buyer's data on the server and then the login itself.
  /// Returns an error message, or null when the account is gone.
  Future<String?> deleteBuyerAccount({String? password}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return 'Please log in again.';
    try {
      final usesPassword = user.providerData.any((p) => p.providerId == 'password');
      if (usesPassword) {
        if (password == null || password.isEmpty) return 'Enter your password.';
        await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email ?? '', password: password));
      } else {
        await user.reauthenticateWithProvider(GoogleAuthProvider());
      }
      await Api.delete('/api/me'); // addresses, saved, notifications, photo… are removed with it
      await user.delete();
      return null;
    } on FirebaseAuthException catch (e) {
      return switch (e.code) {
        'wrong-password' || 'invalid-credential' || 'INVALID_LOGIN_CREDENTIALS' => 'Password is incorrect.',
        'requires-recent-login' => 'Please log out, log in again and then delete your account.',
        'network-request-failed' => 'No internet connection. Check your connection and try again.',
        _ => e.message ?? 'Could not delete the account. Please try again.',
      };
    } on ApiException catch (e) {
      return e.message;
    }
  }
}
