import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Notifikasi FCM. Diabaikan bila google-services.json belum dipasang.
Future<void> startPush() async {
  try {
    await Firebase.initializeApp();
    await FirebaseMessaging.instance.requestPermission();
    await FirebaseMessaging.instance.subscribeToTopic('alerts');
  } catch (_) {}
}

Future<void> stopPush() async {
  try {
    await FirebaseMessaging.instance.unsubscribeFromTopic('alerts').timeout(const Duration(seconds: 5));
  } catch (_) {}
}
