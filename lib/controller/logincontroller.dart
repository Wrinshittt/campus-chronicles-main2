import 'package:campus_chronicles/components/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:campus_chronicles/auth/auth_service.dart';

class LoginController {
  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool isHidden = true;

  final AuthService _authService = AuthService();

  Future<String> _getRole(String uid) async {
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    final data = doc.data();
    final role = data?['role'];
    if (role is String && role.trim().isNotEmpty)
      return role.trim().toLowerCase();
    return 'user';
  }

  Future<bool> login(BuildContext context) async {
    if (!formKey.currentState!.validate()) return false;

    try {
      final cred = await _authService.signInWithEmailAndPassword(
        emailController.text.trim(),
        passwordController.text.trim(),
      );

      final user = cred.user;
      if (user == null) {
        await showAppDialog(
          context,
          title: 'Login failed',
          message: 'No user returned from Firebase. Please try again.',
          primaryButtonText: 'OK',
        );
        return false;
      }

      // ✅ Role from Firestore (NO custom claims)
      final role = await _getRole(user.uid);
      final isStaff = (role == 'admin' || role == 'moderator');

      // ✅ if not verified and not staff -> block + offer resend
      if (!user.emailVerified && !isStaff) {
        await showAppDialog(
          context,
          title: 'Email not verified',
          message:
              'Your email is not verified yet.\n\nPlease open your inbox and click the verification link.\n\n'
              'Would you like to resend the verification email?',
          primaryButtonText: 'Resend',
          secondaryButtonText: 'Close',
          onPrimaryPressed: () async {
            try {
              await user.sendEmailVerification();
              await showAppDialog(
                context,
                title: 'Verification sent',
                message:
                    'We resent the verification email to:\n\n${user.email ?? ''}\n\n'
                    'Check your inbox (and spam folder).',
                primaryButtonText: 'OK',
              );
            } catch (e) {
              await showAppDialog(
                context,
                title: 'Resend failed',
                message:
                    'Could not resend verification email. Please try again later.\n\n$e',
                primaryButtonText: 'OK',
              );
            }
          },
        );

        await _authService.signOut();
        return false;
      }

      return true;
    } on fb.FirebaseAuthException catch (e) {
      String title = 'Login failed';
      String message;

      switch (e.code) {
        case 'user-not-found':
          message = 'No account found for that email.\n\nTry signing up first.';
          break;
        case 'wrong-password':
          message = 'Incorrect password. Please try again.';
          break;
        case 'invalid-email':
          message = 'That email address is not valid.';
          break;
        case 'too-many-requests':
          message = 'Too many attempts. Please wait a bit and try again later.';
          break;
        case 'network-request-failed':
          message =
              'Network error. Please check your internet connection and try again.';
          break;
        case 'user-disabled':
          // if you ever disable users from console
          message = 'This account has been disabled. Please contact support.';
          break;
        default:
          message = e.message ?? 'Login failed. Please try again.';
      }

      await showAppDialog(
        context,
        title: title,
        message: message,
        primaryButtonText: 'OK',
      );

      return false;
    } catch (e) {
      await showAppDialog(
        context,
        title: 'Login failed',
        message: 'Something went wrong:\n\n$e',
        primaryButtonText: 'OK',
      );
      return false;
    }
  }

  String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) return 'Email is required.';
    return null;
  }

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required.';
    return null;
  }

  void dispose() {
    emailController.dispose();
    passwordController.dispose();
  }
}
