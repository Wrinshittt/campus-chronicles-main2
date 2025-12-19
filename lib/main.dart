// lib/main.dart
import 'package:campus_chronicles/services/push_notifications_service.dart';
import 'package:campus_chronicles/views/admin/admin_approval.dart';
import 'package:campus_chronicles/views/admin/admin_login.dart';
import 'package:campus_chronicles/views/admin/admin_reports.dart';
import 'package:campus_chronicles/views/login.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'package:campus_chronicles/auth/auth_gate.dart';
import 'package:campus_chronicles/route/route.dart' as app_route;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await NotificationService.instance.init();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      // This is your root screen that decides login/home
      // home: const AdminLoginScreen(),
      home: LoginScreen(),

      // 🔥 This line connects your route.dart switch to Navigator.pushNamed
      onGenerateRoute: app_route.controller,

      // Optional but nice: set a name used for initial route if you ever use it
      // initialRoute: app_route.landing,
    );
  }
}
