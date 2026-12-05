import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/api.dart';
import '../models/models.dart';

/// Holds the signed-in Firebase user and their Khoj profile (from the API server's /api/me).
/// The router listens to this to decide which screens are allowed.
class AuthController extends ChangeNotifier {
  AuthController() {
    _authSub = _auth.authStateChanges().listen(_onAuth);
  }

  final _auth = FirebaseAuth.instance;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<dynamic>? _profileSub;

  User? user;
  AppUser? profile;

  /// True once Firebase has told us whether someone is signed in.
  bool ready = false;

  /// True while we wait for the profile after sign-in.
  bool loadingProfile = false;

  /// Set when the profile couldn't be loaded (e.g. the server isn't running).
  String? profileError;

  bool get signedIn => user != null;
  Role? get role => profile?.role;

  void _onAuth(User? u) {
    user = u;
    _profileSub?.cancel();
    profile = null;
    profileError = null;
    Api.reset();
    if (u == null) {
      loadingProfile = false;
      ready = true;
      notifyListeners();
      return;
    }
    loadingProfile = true;
    notifyListeners();
    // Refreshed every 30 s and straight after any change made from this phone.
    _profileSub = Api.watch('/api/me', every: const Duration(seconds: 30)).listen((j) {
      profile = j == null ? null : AppUser.fromJson(jsonMap(j));
      profileError = null;
      loadingProfile = false;
      ready = true;
      notifyListeners();
    }, onError: (Object e) {
      profileError = '$e';
      loadingProfile = false;
      ready = true;
      notifyListeners();
    });
  }

  /// The signed-in user's profile, or null when there is none yet.
  Future<AppUser?> _fetchProfile() async {
    final j = await Api.get('/api/me', nullIfMissing: true);
    return j == null ? null : AppUser.fromJson(jsonMap(j));
  }

  /// Email + password log-in. [asRole] comes from the Buyer | Supplier switch.
  /// Returns null on success, or a message to show.
  Future<String?> signIn({required String email, required String password, required Role asRole}) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      final p = await _fetchProfile();
      if (p == null) {
        await _auth.signOut();
        return 'No Khoj profile found for this account. Please create an account first.';
      }
      if (p.role == Role.admin) {
        await _auth.signOut();
        return 'Administrator accounts use the Khoj admin portal on the web.';
      }
      if (p.role != asRole) {
        await _auth.signOut();
        return p.role == Role.supplier
            ? 'This is a supplier account. Switch to "Supplier" above to log in.'
            : 'This is a buyer account. Switch to "Buyer" above to log in.';
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return authMessage(e);
    } on ApiException catch (e) {
      await _auth.signOut();
      return e.message;
    } catch (e) {
      return 'Something went wrong. Please try again.';
    }
  }

  /// Admin portal log-in: only accounts with role "admin" get in.
  Future<String?> signInAdmin({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      final p = await _fetchProfile();
      if (p == null || p.role != Role.admin) {
        await _auth.signOut();
        return 'This account is not a Khoj administrator. Buyers and suppliers use the Khoj mobile app.';
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return authMessage(e);
    } on ApiException catch (e) {
      await _auth.signOut();
      return e.message;
    } catch (e) {
      return 'Something went wrong. Please try again.';
    }
  }

  /// Creates a buyer account: the Firebase login, then the profile on the server.
  Future<String?> signUpBuyer({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String buyerType,
    required String lang,
  }) async {
    UserCredential? cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      await cred.user!.updateDisplayName(name.trim());
      await Api.post('/api/me/buyer', {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'phone': phone.trim(),
        'buyerType': buyerType,
        'lang': lang,
      });
      return null;
    } on FirebaseAuthException catch (e) {
      return authMessage(e);
    } catch (e) {
      // Login was made but the profile could not be saved: remove the login so they can try again.
      try {
        await cred?.user?.delete();
      } catch (_) {}
      return e is ApiException ? e.message : 'Could not create your account. Please try again.';
    }
  }

  /// Creates a supplier account: the Firebase login, then (on the server, all together)
  /// the profile, the business (status "pending" until an admin verifies it) and the documents.
  Future<String?> signUpSupplier({
    required String businessName,
    required String contactPerson,
    required String email,
    required String businessPhone,
    required String password,
    required String businessType,
    required String address,
    required String city,
    required double lat,
    required double lng,
    required String panVat,
    required String regNo,
    required List<String> categories,
    required Map<String, Uint8List> documents,
    required String lang,
  }) async {
    UserCredential? cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      await cred.user!.updateDisplayName(contactPerson.trim());
      await Api.post('/api/me/supplier', {
        'businessName': businessName.trim(),
        'contactPerson': contactPerson.trim(),
        'email': email.trim().toLowerCase(),
        'businessPhone': businessPhone.trim(),
        'businessType': businessType,
        'address': address.trim(),
        'city': city,
        'lat': lat,
        'lng': lng,
        'panVat': panVat.trim(),
        'regNo': regNo.trim(),
        'categories': categories,
        'documents': documents.map((k, v) => MapEntry(k, base64Encode(v))),
        'lang': lang,
      });
      return null;
    } on FirebaseAuthException catch (e) {
      return authMessage(e);
    } catch (e) {
      try {
        await cred?.user?.delete();
      } catch (_) {}
      return e is ApiException ? e.message : 'Could not create your supplier account. Please try again.';
    }
  }

  /// "Continue with Google" — buyers only. Creates a buyer profile the first time.
  Future<String?> signInWithGoogle({required String lang}) async {
    try {
      final provider = GoogleAuthProvider()..addScope('email');
      final cred = kIsWeb ? await _auth.signInWithPopup(provider) : await _auth.signInWithProvider(provider);
      final u = cred.user!;
      // Returns the existing profile, or creates a buyer profile the first time.
      final j = await Api.post('/api/me/buyer', {
        'name': u.displayName ?? 'Khoj buyer',
        'email': (u.email ?? '').toLowerCase(),
        'phone': u.phoneNumber ?? '',
        'buyerType': 'Individual',
        'lang': lang,
      });
      if (AppUser.fromJson(jsonMap(j)).role != Role.buyer) {
        await _auth.signOut();
        return 'Google sign-in is for buyers. Suppliers and admins log in with email and password.';
      }
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'web-context-canceled' || e.code == 'popup-closed-by-user' || e.code == 'canceled') {
        return 'Google sign-in was cancelled.';
      }
      return authMessage(e);
    } on ApiException catch (e) {
      await _auth.signOut();
      return e.message;
    } catch (e) {
      return 'Google sign-in failed. Please try again.';
    }
  }

  Future<String?> sendReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      // Don't reveal whether an account exists.
      if (e.code == 'user-not-found') return null;
      return authMessage(e);
    }
  }

  /// Saves profile changes (name, phone, city, area, language…). Role can never change here.
  Future<void> updateProfile(Map<String, Object?> data) async {
    if (user == null) return;
    await Api.patch('/api/me', data);
  }

  /// Changes the password after checking the current one (Firebase asks for a recent log-in).
  Future<String?> changePassword({required String current, required String next}) async {
    final u = user;
    final email = u?.email;
    if (u == null || email == null) return 'Please log in again.';
    try {
      await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: email, password: current));
      await u.updatePassword(next);
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential' || e.code == 'INVALID_LOGIN_CREDENTIALS') {
        return 'Current password is incorrect.';
      }
      return authMessage(e);
    }
  }

  Future<void> signOut() => _auth.signOut();

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}

String authMessage(FirebaseAuthException e) => switch (e.code) {
      'invalid-email' => 'Enter a valid email address.',
      'user-disabled' => 'This account has been disabled. Contact Khoj support.',
      'user-not-found' || 'wrong-password' || 'invalid-credential' || 'INVALID_LOGIN_CREDENTIALS' =>
        'Email or password is incorrect.',
      'email-already-in-use' => 'An account already exists with this email. Try logging in.',
      'weak-password' => 'Use at least 8 characters for your password.',
      'network-request-failed' => 'No internet connection. Check your connection and try again.',
      'too-many-requests' => 'Too many attempts. Please wait a few minutes and try again.',
      'operation-not-allowed' => 'This sign-in method is not enabled in Firebase.',
      _ => e.message ?? 'Something went wrong. Please try again.',
    };

/// "Everest Hardware" -> "EH", "Khoj" -> "KH".
String initialsOf(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return 'S';
  if (words.length == 1) return words.first.substring(0, words.first.length >= 2 ? 2 : 1).toUpperCase();
  return (words[0][0] + words[1][0]).toUpperCase();
}
