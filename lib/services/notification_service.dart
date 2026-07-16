import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  static GlobalKey<NavigatorState>? navigatorKey;

  Future<void> initialize() async {
    try {
      await _fcm.requestPermission(alert: true, badge: true, sound: true);
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);
      final RemoteMessage? initialMessage = await _fcm.getInitialMessage();
      if (initialMessage != null) {
        Future.delayed(const Duration(milliseconds: 1000), () {
          _handleNotificationTap(initialMessage);
        });
      }
    } catch (e) {
      debugPrint('FCM initialization failed: $e');
    }
  }

  Future<void> saveToken() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // 5 second timeout — prevents login hanging on WiFi networks
      // that block or throttle Google FCM endpoints
      final token = await _fcm.getToken().timeout(
            const Duration(seconds: 5),
            onTimeout: () => null,
          );
      if (token == null) return;

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _fcm.onTokenRefresh.listen((newToken) async {
        final currentUser = FirebaseAuth.instance.currentUser;
        if (currentUser == null) return;
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .set({
          'fcmToken': newToken,
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });
    } catch (e) {
      debugPrint('FCM saveToken failed: $e');
    }
  }

  Future<void> removeToken() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({'fcmToken': FieldValue.delete()});

      await _fcm.deleteToken();
    } catch (e) {
      debugPrint('FCM removeToken failed: $e');
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    final data = message.data;
    final type = data['type'] ?? '';
    final jobId = data['jobId'] ?? '';

    final context = navigatorKey?.currentContext;
    if (context == null) return;

    switch (type) {
      case 'job_accepted':
      case 'fee_verified':
      case 'quote_received':
      case 'work_started':
      case 'work_completed':
      case 'job_cancelled':
        if (jobId.isNotEmpty) {
          Navigator.of(context).pushNamed(
            '/job_tracking',
            arguments: {'jobId': jobId},
          );
        }
        break;

      case 'new_job_broadcast':
      case 'job_reassigned':
      case 'payment_received':
        if (jobId.isNotEmpty) {
          Navigator.of(context).pushNamed(
            '/job_detail',
            arguments: {'jobId': jobId},
          );
        }
        break;

      case 'new_job_created':
      case 'receipt_uploaded':
      case 'complaint_filed':
        if (jobId.isNotEmpty) {
          Navigator.of(context).pushNamed(
            '/admin_job_detail',
            arguments: {'jobId': jobId},
          );
        }
        break;
    }
  }
}
