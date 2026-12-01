import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../screens/order_detail_screen.dart';

/// Firebase Cloud Messaging: saves the device token on the user profile (the Vercel
/// /api/notify function pushes to it) and routes notification taps to the order.
class Push {
  static final navigatorKey = GlobalKey<NavigatorState>();
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  static void init() {
    // Foreground: Android doesn't show a system notification, so show an in-app banner.
    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n == null) return;
      final orderId = m.data['orderId'];
      messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text('${n.title ?? 'AquaPure'}\n${n.body ?? ''}'),
          duration: const Duration(seconds: 5),
          action: orderId == null ? null : SnackBarAction(label: 'VIEW', onPressed: () => _openOrder(orderId)),
        ),
      );
    });
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
    FirebaseMessaging.instance.getInitialMessage().then((m) {
      if (m != null) Future.delayed(const Duration(seconds: 2), () => _handleTap(m));
    });
  }

  static void _handleTap(RemoteMessage m) {
    final id = m.data['orderId'];
    if (id != null) _openOrder(id);
  }

  static void _openOrder(String id) =>
      navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: id)));

  static Future<void> register(String uid) async {
    try {
      final fm = FirebaseMessaging.instance;
      final settings = await fm.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      Future<void> save(String? t) async {
        if (t == null) return;
        await FirebaseFirestore.instance.collection('users').doc(uid).update({'fcmToken': t, 'fcmPlatform': 'android'});
      }

      await save(await fm.getToken());
      fm.onTokenRefresh.listen(save);
    } catch (e) {
      debugPrint('FCM registration failed: $e');
    }
  }

  static void toast(String msg) {
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }
}
