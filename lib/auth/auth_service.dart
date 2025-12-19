import 'package:campus_chronicles/model/user_metadata.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final fb.FirebaseAuth _auth = fb.FirebaseAuth.instance;
  final CollectionReference _users =
      FirebaseFirestore.instance.collection('users');

  /// Sign in with email & password
  /// ✅ Also "repairs" the Firestore user doc so email/is_banned/role exist.
  Future<fb.UserCredential> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = cred.user;
    if (user != null) {
      await _ensureUserDocDefaults(user);
    }

    return cred;
  }

  /// Sign up + create user metadata in Firestore + send email verification
  Future<fb.UserCredential> signUpWithEmailAndPassword(
    String email,
    String password,
    String fullName,
  ) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = cred.user;
    if (user == null) {
      throw Exception('User is null after sign up');
    }

    final parts = fullName.trim().split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty ? parts.first : '';
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';

    final meta = UserMetadata(
      userId: user.uid,
      firstName: firstName,
      lastName: lastName,
      role: 'user', // ✅ force default role
      // avatarUrl stays null by default
    );

    // ✅ store metadata in Firestore + also store email + is_banned
    await _users.doc(user.uid).set({
      ...meta.toMap(),
      'email': user.email ?? email, // ✅ store Auth email for admin UI
      'is_banned': false, // ✅ default active
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // update display name in Firebase Auth profile
    await user.updateDisplayName(fullName);

    // send email verification
    await user.sendEmailVerification();

    return cred;
  }

  /// Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  /// Stream auth changes (can be used in auth_gate)
  Stream<fb.User?> authStateChanges() => _auth.authStateChanges();

  /// Update user's name in Firestore + Firebase profile
  Future<void> updateUserName(String fullName) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No logged in user');

    final parts = fullName.trim().split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty ? parts.first : '';
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';

    await _users.doc(user.uid).update({
      'first_name': firstName,
      'last_name': lastName,
      'updated_at': FieldValue.serverTimestamp(),
    });

    await user.updateDisplayName(fullName);
  }

  /// ✅ Makes sure existing/old accounts get Firestore fields needed by Admin UI
  Future<void> _ensureUserDocDefaults(fb.User user) async {
    final ref = _users.doc(user.uid);

    final snap = await ref.get();
    final data = (snap.data() as Map<String, dynamic>?) ?? {};

    final updates = <String, dynamic>{};

    // email
    final existingEmail = (data['email'] ?? '').toString().trim();
    final authEmail = (user.email ?? '').trim();
    if (existingEmail.isEmpty && authEmail.isNotEmpty) {
      updates['email'] = authEmail;
    }

    // role (default)
    if (!data.containsKey('role') || (data['role'] ?? '').toString().isEmpty) {
      updates['role'] = 'user';
    }

    // is_banned (default)
    if (!data.containsKey('is_banned')) {
      updates['is_banned'] = false;
    }

    if (updates.isNotEmpty) {
      updates['updated_at'] = FieldValue.serverTimestamp();
      await ref.set(updates, SetOptions(merge: true));
    }
  }
}
