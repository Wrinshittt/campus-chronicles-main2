import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _firestore = FirebaseFirestore.instance;
  final _auth = fb.FirebaseAuth.instance;

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  static const String _androidChannelId = 'campus_chronicles_admin';
  static const String _androidChannelName = 'Admin Alerts';
  static const String _androidChannelDesc = 'Reports and approvals';

  Future<void> init() async {
    if (kIsWeb) return;

    // local notif init
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    const initSettings =
        InitializationSettings(android: androidInit, iOS: iosInit);
    await _local.initialize(initSettings);

    if (Platform.isAndroid) {
      const channel = AndroidNotificationChannel(
        _androidChannelId,
        _androidChannelName,
        description: _androidChannelDesc,
        importance: Importance.max,
      );

      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    }

    // iOS + Android 13+ permission
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    await saveMyFcmToken();

    FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      await saveMyFcmToken(forceToken: token);
    });

    // Foreground -> show local
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final title = message.notification?.title ?? 'Notification';
      final body = message.notification?.body ?? '';
      await showLocal(title: title, body: body);
    });
  }

  Future<void> showLocal({required String title, required String body}) async {
    if (kIsWeb) return;

    const androidDetails = AndroidNotificationDetails(
      _androidChannelId,
      _androidChannelName,
      channelDescription: _androidChannelDesc,
      importance: Importance.max,
      priority: Priority.high,
    );

    const iosDetails = DarwinNotificationDetails();

    const details =
        NotificationDetails(android: androidDetails, iOS: iosDetails);

    await _local.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      details,
    );
  }

  Future<void> saveMyFcmToken({String? forceToken}) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final token = forceToken ?? await FirebaseMessaging.instance.getToken();
    if (token == null || token.trim().isEmpty) return;

    await _firestore.collection('users').doc(user.uid).set({
      'fcm_tokens': FieldValue.arrayUnion([token]),
      'fcm_updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// ✅ staff inbox: admin/mod will read these from /staff_notifications
  /// Writes nested "data" map to match Firestore rules.
  Future<void> createStaffNotification({
    required String title,
    required String message,
    required String
        type, // report_new | report_update | takedown | approval | rejection
    required Map<String, dynamic> data,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final reporterUid = (data['reporter_uid'] ?? user.uid).toString();

    await _firestore.collection('staff_notifications').add({
      'type': type,
      'title': title,
      'message': message,
      'created_at': FieldValue.serverTimestamp(),

      // required by rules for user-created report_new
      'reporter_uid': reporterUid,

      // ✅ nested data
      'data': data,
    });
  }
}
