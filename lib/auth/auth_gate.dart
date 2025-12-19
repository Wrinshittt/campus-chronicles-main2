import 'package:campus_chronicles/components/modalshit.dart';
import 'package:campus_chronicles/services/push_notifications_service.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:campus_chronicles/views/homepage.dart';
import 'package:campus_chronicles/views/login.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  /// ✅ Ensure Firestore stores user's Auth email + ensure is_banned exists
  Future<void> _ensureUserEmailStored(fb.User user) async {
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final doc = await ref.get();
    final data = doc.data() ?? {};

    final existing = (data['email'] ?? '').toString().trim();
    final authEmail = (user.email ?? '').trim();

    // Save email from FirebaseAuth if Firestore is missing it
    if (existing.isEmpty && authEmail.isNotEmpty) {
      await ref.set({
        'email': authEmail,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    // Optional: ensure is_banned exists for older accounts
    if (!data.containsKey('is_banned')) {
      await ref.set({
        'is_banned': false,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  Future<_GateResult> _getGateResult(String uid) async {
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();

    final data = doc.data() ?? {};

    // --- role ---
    final roleRaw = (data['role'] ?? 'user').toString().trim().toLowerCase();
    final role = roleRaw.isEmpty ? 'user' : roleRaw;

    // --- ban check ---
    final isBanned = data['is_banned'] == true;

    DateTime? bannedUntil;
    final rawUntil = data['banned_until'];
    if (rawUntil is Timestamp) bannedUntil = rawUntil.toDate();

    // If banned_until exists and is already past, treat as NOT banned
    bool bannedActive = false;
    if (isBanned) {
      if (bannedUntil == null) {
        bannedActive = true; // permanent ban
      } else {
        bannedActive = bannedUntil.isAfter(DateTime.now());
      }
    }

    return _GateResult(
      role: role,
      isBanned: bannedActive,
      bannedUntil: bannedUntil,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<fb.User?>(
      stream: fb.FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return const Scaffold(
            body:
                Center(child: Text('Error occurred. Please restart the app.')),
          );
        }

        final user = snapshot.data;
        if (user == null) return const LoginScreen();

        // ✅ Store email/is_banned in Firestore if missing (best-effort)
        _ensureUserEmailStored(user);

        return FutureBuilder<_GateResult>(
          future: _getGateResult(user.uid),
          builder: (context, gateSnap) {
            if (gateSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final gate = gateSnap.data;

            // If something went wrong reading, be safe and treat as user
            final role = (gate?.role ?? 'user').toLowerCase();
            final isAdmin = role == 'admin';
            final isModerator = role == 'moderator';

            // ✅ If banned: show modal, then logout, then go to LoginScreen
            if (gate?.isBanned == true) {
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                final until = gate?.bannedUntil;
                final msg = (until == null)
                    ? 'Your account has been banned.'
                    : 'Your account has been banned until:\n\n${until.toLocal().toString().substring(0, 16)}';

                await CrudModals.error(
                  context,
                  title: 'Account banned',
                  message: msg,
                  buttonText: 'Okay',
                );

                await fb.FirebaseAuth.instance.signOut();
              });

              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            // ✅ init FCM + token saving
            NotificationService.instance.init();

            return Homepage(
              isAdmin: isAdmin,
              isModerator: isModerator,
            );
          },
        );
      },
    );
  }
}

class _GateResult {
  final String role;
  final bool isBanned;
  final DateTime? bannedUntil;

  _GateResult({
    required this.role,
    required this.isBanned,
    required this.bannedUntil,
  });
}
