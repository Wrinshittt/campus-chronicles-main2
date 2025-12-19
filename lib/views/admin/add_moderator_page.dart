import 'dart:math';

import 'package:campus_chronicles/components/modalshit.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

// ✅ Required if you used FlutterFire CLI
import 'package:campus_chronicles/firebase_options.dart';

class AddModeratorPage extends StatefulWidget {
  const AddModeratorPage({super.key});

  @override
  State<AddModeratorPage> createState() => _AddModeratorPageState();
}

class _AddModeratorPageState extends State<AddModeratorPage> {
  final _formKey = GlobalKey<FormState>();

  final _firstCtrl = TextEditingController();
  final _lastCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  bool _busy = false;
  bool _hidePass = true;

  final _firestore = FirebaseFirestore.instance;
  final _auth = fb.FirebaseAuth.instance;

  // ---------------- THEME ----------------
  static const Color _pageBg = Color(0xFFF6F7FB);
  static const Color _accent = Color(0xFFB71C1C);
  static const Color _border = Color(0xFFE7E7EF);

  @override
  void initState() {
    super.initState();
    _passCtrl.text = _generateTempPassword();
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String _generateTempPassword() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#';
    final r = Random.secure();
    return List.generate(10, (_) => chars[r.nextInt(chars.length)]).join();
  }

  String? _req(String? v, String name) {
    if (v == null || v.trim().isEmpty) return '$name is required.';
    return null;
  }

  String? _emailVal(String? v) {
    if (v == null || v.trim().isEmpty) return 'Email is required.';
    if (!v.contains('@')) return 'Enter a valid email.';
    return null;
  }

  Future<bool> _isAdmin() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;

    final doc = await _firestore.collection('users').doc(uid).get();
    final role = (doc.data()?['role'] ?? '').toString().toLowerCase();
    return role == 'admin';
  }

  Future<fb.FirebaseAuth> _secondaryAuth() async {
    // Create or reuse a secondary Firebase app
    FirebaseApp app;
    try {
      app = Firebase.app('Secondary');
    } catch (_) {
      app = await Firebase.initializeApp(
        name: 'Secondary',
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    return fb.FirebaseAuth.instanceFor(app: app);
  }

  Future<void> _createModerator() async {
    if (!_formKey.currentState!.validate()) return;

    final isAdmin = await _isAdmin();
    if (!isAdmin) {
      if (!mounted) return;
      await CrudModals.error(
        context,
        title: 'Access denied',
        message: 'Admin only.',
        buttonText: 'Okay',
      );
      return;
    }

    setState(() => _busy = true);

    final first = _firstCtrl.text.trim();
    final last = _lastCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text.trim();

    try {
      final secAuth = await _secondaryAuth();

      // ✅ create user WITHOUT logging out admin
      final cred = await secAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final newUser = cred.user;
      if (newUser == null) {
        throw Exception('Failed to create moderator account.');
      }

      await newUser.sendEmailVerification();

      // ✅ save user metadata in Firestore
      await _firestore.collection('users').doc(newUser.uid).set({
        'user_id': newUser.uid,
        'first_name': first,
        'last_name': last,
        'email': email,
        'role': 'moderator',
        'avatar_url': '',
        'created_at': DateTime.now().toIso8601String(),
      });

      // sign out from secondary auth to keep it clean
      await secAuth.signOut();

      if (!mounted) return;

      await CrudModals.success(
        context,
        title: 'Moderator created',
        message:
            'Account created for:\n$email\n\nA verification email was sent.\n\nTemporary password:\n$password',
        buttonText: 'Done',
      );

      Navigator.pop(context, true);
    } on fb.FirebaseAuthException catch (e) {
      if (!mounted) return;

      String msg = e.message ?? e.code;
      if (e.code == 'email-already-in-use') {
        msg = 'That email is already registered.';
      } else if (e.code == 'weak-password') {
        msg = 'Password is too weak.';
      } else if (e.code == 'invalid-email') {
        msg = 'Invalid email address.';
      }

      await CrudModals.error(
        context,
        title: 'Failed',
        message: msg,
        buttonText: 'Okay',
      );
    } catch (e) {
      if (!mounted) return;
      await CrudModals.error(
        context,
        title: 'Failed',
        message: '$e',
        buttonText: 'Okay',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        title: const Text('Add Moderator'),
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _border),
                boxShadow: const [
                  BoxShadow(
                    blurRadius: 18,
                    offset: Offset(0, 8),
                    color: Color(0x12000000),
                  )
                ],
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    const Text(
                      'Create a Moderator account',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: _accent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'This will create a new user with role = moderator and send email verification.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _firstCtrl,
                      validator: (v) => _req(v, 'First name'),
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: 'First name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _lastCtrl,
                      validator: (v) => _req(v, 'Last name'),
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: 'Last name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _emailCtrl,
                      validator: _emailVal,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passCtrl,
                      obscureText: _hidePass,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty)
                          return 'Password is required.';
                        if (v.trim().length < 6)
                          return 'Password must be at least 6 characters.';
                        return null;
                      },
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: 'Temporary password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _hidePass = !_hidePass),
                          icon: Icon(_hidePass
                              ? Icons.visibility_off
                              : Icons.visibility),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _busy
                            ? null
                            : () => setState(
                                () => _passCtrl.text = _generateTempPassword()),
                        icon: const Icon(Icons.refresh_rounded, color: _accent),
                        label: const Text(
                          'Generate new password',
                          style: TextStyle(
                              color: _accent, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _busy ? null : _createModerator,
                        child: _busy
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.4, color: Colors.white),
                              )
                            : const Text(
                                'CREATE MODERATOR',
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
