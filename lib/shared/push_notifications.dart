import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Push is opt-in and supplementary. The database notification history is authoritative.
class PushNotifications {
  StreamSubscription<String>? _tokens;
  StreamSubscription<RemoteMessage>? _foreground, _opened;
  String? token;

  Future<void> enable({
    required Future<void> Function(String) register,
    required Future<void> Function() refresh,
  }) async {
    if (kIsWeb) {
      throw Exception(
        'Staff web uses the in-app notification inbox. Mobile push is available in the Android and iOS apps.',
      );
    }
    await _initialize();
    final messaging = FirebaseMessaging.instance;
    final permission = await messaging.requestPermission();
    if (permission.authorizationStatus == AuthorizationStatus.denied) {
      throw Exception(
        'Notifications are disabled. You can enable them in your phone settings.',
      );
    }
    // Apple must finish APNs registration before FCM can issue a token.
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        await messaging.getAPNSToken() == null) {
      throw Exception(
        'Your phone is still registering for notifications. Please try again shortly.',
      );
    }
    await _tokens?.cancel();
    await _foreground?.cancel();
    await _opened?.cancel();
    final registration = Completer<String>();
    _tokens = messaging.onRegistered.listen((value) async {
      token = value;
      if (!registration.isCompleted) {
        registration.complete(value);
        return;
      }
      try {
        await register(value);
      } catch (_) {
        /* Retry when the user enables push again. */
      }
    });
    await messaging.register();
    token = await registration.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () =>
          throw Exception('Device registration timed out. Please try again.'),
    );
    await register(token!);
    _foreground = FirebaseMessaging.onMessage.listen(
      (_) => unawaited(refresh()),
    );
    _opened = FirebaseMessaging.onMessageOpenedApp.listen(
      (_) => unawaited(refresh()),
    );
    if (await messaging.getInitialMessage() != null) await refresh();
  }

  Future<void> _initialize() async {
    const apiKey = String.fromEnvironment('FCM_API_KEY');
    if (Firebase.apps.isEmpty) {
      try {
        await Firebase.initializeApp(
          options: apiKey.isEmpty
              ? null
              : const FirebaseOptions(
                  apiKey: apiKey,
                  appId: String.fromEnvironment('FCM_APP_ID'),
                  messagingSenderId: String.fromEnvironment('FCM_SENDER_ID'),
                  projectId: String.fromEnvironment('FCM_PROJECT_ID'),
                  iosBundleId: String.fromEnvironment('FCM_IOS_BUNDLE_ID'),
                ),
        );
      } catch (_) {
        throw Exception(
          'Push has not been configured for this app build. Your in-app notification inbox still works.',
        );
      }
    }
  }

  Future<void> resume({
    required Future<void> Function(String) register,
    required Future<void> Function() refresh,
  }) async {
    if (kIsWeb) return;
    await _initialize();
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    if (settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional) {
      await enable(register: register, refresh: refresh);
    }
  }

  Future<void> stop() async {
    await _tokens?.cancel();
    await _foreground?.cancel();
    await _opened?.cancel();
  }

  Future<void> unregister() async {
    await stop();
    token = null;
    if (kIsWeb || Firebase.apps.isEmpty) return;
    try {
      await FirebaseMessaging.instance.unregister().timeout(
        const Duration(seconds: 5),
      );
    } catch (_) {
      // Local sign-out must complete even offline. Server delivery contains no private details.
    }
  }
}
