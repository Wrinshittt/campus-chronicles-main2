import 'package:campus_chronicles/components/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:campus_chronicles/auth/auth_service.dart';
import 'package:campus_chronicles/route/route.dart' as route;

class RegisterController {
  final formKey = GlobalKey<FormState>();

  final TextEditingController firstnameController = TextEditingController();
  final TextEditingController lastnameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmpasswordController =
      TextEditingController();

  bool isHidden = true;
  bool isHiddenConfirm = true;

  final AuthService _authService = AuthService();

  /// Called from the SIGN UP button in the UI
  Future<void> performRegistration(BuildContext context) async {
    if (!formKey.currentState!.validate()) return;

    final fullName =
        '${firstnameController.text.trim()} ${lastnameController.text.trim()}';
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    try {
      await _authService.signUpWithEmailAndPassword(
        email,
        password,
        fullName,
      );

      // ✅ At this point user is created & verification email sent.
      // Show a nice modal instead of a SnackBar.
      await showAppDialog(
        context,
        title: 'Verify your email',
        message:
            'We\'ve sent a verification link to:\n\n$email\n\nPlease open your email, '
            'click the verification link, then come back and log in.',
        primaryButtonText: 'Go to Login',
        onPrimaryPressed: () {
          Navigator.pushReplacementNamed(context, route.login);
        },
      );

      // (No need for SnackBar anymore)
    } on fb.FirebaseAuthException catch (e) {
      String message;

      if (e.code == 'email-already-in-use') {
        message =
            'That email is already registered.\nWould you like to go to the login screen instead?';

        await showAppDialog(
          context,
          title: 'Email already registered',
          message: message,
          primaryButtonText: 'Go to Login',
          secondaryButtonText: 'Cancel',
          onPrimaryPressed: () {
            Navigator.pushReplacementNamed(context, route.login);
          },
        );
        return;
      } else if (e.code == 'weak-password') {
        message = 'The password is too weak. Please choose a stronger one.';
      } else if (e.code == 'invalid-email') {
        message = 'The email address is not valid.';
      } else {
        message = e.message ?? 'Registration failed. Please try again.';
      }

      await showAppDialog(
        context,
        title: 'Registration failed',
        message: message,
        primaryButtonText: 'OK',
      );
    } catch (e) {
      // Any non-Firebase errors (e.g. Firestore write) end up here
      await showAppDialog(
        context,
        title: 'Registration failed',
        message: 'Something went wrong: $e',
        primaryButtonText: 'OK',
      );
    }
  }

  // ---------- Validators ----------
  String? validateField(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required.';
    }
    return null;
  }

  String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email is required.';
    }
    return null;
  }

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required.';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  String? validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != passwordController.text) {
      return 'Passwords do not match.';
    }
    return null;
  }

  void dispose() {
    firstnameController.dispose();
    lastnameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmpasswordController.dispose();
  }
}
