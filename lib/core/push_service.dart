import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'api_client.dart';

class PushService {
  static bool _initialized = false;
  static bool _listenerBound = false;
  static final StreamController<RemoteMessage> _onMessageController =
      StreamController<RemoteMessage>.broadcast();
  static final StreamController<RemoteMessage> _onMessageOpenedController =
      StreamController<RemoteMessage>.broadcast();

  static Stream<RemoteMessage> get onMessage => _onMessageController.stream;
  static Stream<RemoteMessage> get onMessageOpened => _onMessageOpenedController.stream;

  static Future<RemoteMessage?> getInitialMessage() async {
    try {
      if (!_initialized) {
        await Firebase.initializeApp();
        _initialized = true;
      }
      return await FirebaseMessaging.instance.getInitialMessage();
    } catch (_) {
      return null;
    }
  }

  static Future<void> initAndRegister(ApiClient api) async {
    try {
      if (!_initialized) {
        await Firebase.initializeApp();
        _initialized = true;
      }

      if (!_listenerBound) {
        _listenerBound = true;
        FirebaseMessaging.onMessage.listen((message) {
          _onMessageController.add(message);
        });
        FirebaseMessaging.onMessageOpenedApp.listen((message) {
          _onMessageOpenedController.add(message);
        });
      }

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      await messaging.subscribeToTopic('app_updates');

      final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
      final fcmToken = await messaging.getToken();
      if (fcmToken != null && fcmToken.isNotEmpty) {
        await api.dio.post('/hr/device-token', data: {
          'token': fcmToken,
          'platform': platform,
        });
      }

      messaging.onTokenRefresh.listen((newToken) async {
        try {
          await api.dio.post('/hr/device-token', data: {
            'token': newToken,
            'platform': platform,
          });
        } catch (_) {}
      });
    } catch (_) {
      // Aman diabaikan jika google-services.json belum dipasang
    }
  }
}
