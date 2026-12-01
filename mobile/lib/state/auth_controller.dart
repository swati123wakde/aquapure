import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/api.dart';
import '../services/push.dart';

/// Signed-in user + live Firestore profile. Role / dealer approval changes made in the
/// admin panel stream in immediately, so a dealer's app unlocks the moment they're approved.
class AuthController extends ChangeNotifier {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  StreamSubscription? _authSub, _profileSub;

  User? user;
  Map<String, dynamic>? profile;
  bool initializing = true;

  AuthController() {
    _authSub = _auth.authStateChanges().listen(_onUser);
  }

  String get uid => user!.uid;
  String get role => profile?['role'] ?? 'customer';
  bool get isDealer => role == 'dealer';
  bool get dealerApproved => profile?['dealerStatus'] == 'approved';
  String get name => profile?['name'] ?? '';
  int get wallet => (profile?['walletBalance'] as num?)?.toInt() ?? 0;
  List<Map<String, dynamic>> get addresses =>
      List<Map<String, dynamic>>.from((profile?['addresses'] as List?)?.map((e) => Map<String, dynamic>.from(e)) ?? []);

  void _onUser(User? u) {
    user = u;
    _profileSub?.cancel();
    if (u == null) {
      profile = null;
      initializing = false;
      notifyListeners();
      return;
    }
    _profileSub = _db
        .collection('users')
        .doc(u.uid)
        .snapshots()
        .listen(
          (snap) {
            final firstLoad = profile == null && snap.exists;
            profile = snap.exists ? {'id': snap.id, ...snap.data()!} : null;
            initializing = false;
            notifyListeners();
            if (firstLoad) Push.register(u.uid); // save FCM token once the profile exists
          },
          onError: (_) {
            initializing = false;
            notifyListeners();
          },
        );
    notifyListeners();
  }

  Future<void> login(String email, String password) => _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  static String _referralCode(String name, String uid) {
    final letters = name.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    return (letters.length >= 4 ? letters.substring(0, 4) : letters.padRight(4, 'X')) + uid.substring(0, 4).toUpperCase();
  }

  /// Creates the auth account + users/{uid}. Returns an optional referral message.
  Future<String?> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String role,
    String? businessName,
    String? gstin,
    String? city,
    String? referral,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    await cred.user!.updateDisplayName(name);
    final data = <String, dynamic>{
      'name': name,
      'email': email.trim().toLowerCase(),
      'phone': phone,
      'role': role,
      'referralCode': _referralCode(name, cred.user!.uid),
      'walletBalance': 0,
      'addresses': [],
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (role == 'dealer') {
      data.addAll({'dealerStatus': 'pending', 'businessName': businessName, 'gstin': gstin, 'city': city});
    }
    await _db.collection('users').doc(cred.user!.uid).set(data);
    if (referral != null && referral.trim().isNotEmpty) {
      try {
        final r = await Api.post('/api/referral', {'code': referral.trim().toUpperCase()});
        return r['message'] as String?;
      } catch (e) {
        return 'Referral not applied: $e';
      }
    }
    return null;
  }

  Future<void> addAddress(Map<String, dynamic> a) => _db.collection('users').doc(uid).update({
    'addresses': FieldValue.arrayUnion([a]),
  });

  Future<void> removeAddress(Map<String, dynamic> a) => _db.collection('users').doc(uid).update({
    'addresses': FieldValue.arrayRemove([a]),
  });

  Future<void> logout() => _auth.signOut();

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}

String authErrorMessage(Object e) {
  if (e is FirebaseAuthException) {
    return switch (e.code) {
      'invalid-credential' || 'wrong-password' || 'user-not-found' => 'Wrong email or password.',
      'invalid-email' => 'Please enter a valid email.',
      'email-already-in-use' => 'An account with this email already exists.',
      'weak-password' => 'Password must be at least 6 characters.',
      'too-many-requests' => 'Too many attempts. Try again later.',
      'network-request-failed' => 'No internet connection.',
      _ => e.message ?? e.code,
    };
  }
  return e.toString();
}
