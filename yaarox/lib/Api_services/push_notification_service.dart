import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';
import '../Screens/notification_page.dart';
import 'auth_service.dart';
import 'notification_service.dart';

Future<bool>? _firebaseInitialization;

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await _initializeFirebase();
}

Future<bool> _initializeFirebase() {
  return _firebaseInitialization ??= _initializeFirebaseOnce();
}

Future<bool> _initializeFirebaseOnce() async {
  if (Firebase.apps.isNotEmpty) return true;

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  return true;
}

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const _pendingNotificationKey = 'pending_notification_deep_link';

  static const _deviceTokenKey = 'notification_device_token';

  final NotificationService _notificationService = NotificationService();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _localNotificationsInitialized = false;
  bool _tokenListenerInitialized = false;

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;

  Future<void> initialize() async {
    try {
      await _initializeFirebase();

      if (_initialized) return;

      await _initializeLocalNotifications();

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      _foregroundSubscription = FirebaseMessaging.onMessage.listen(
        _showForegroundNotification,
        onError: (Object error) {
          debugPrint('Foreground FCM error: $error');
        },
      );

      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        _handleOpenedMessage,
      );

      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
            alert: false,
            badge: true,
            sound: false,
          );

      final initialMessage = await FirebaseMessaging.instance
          .getInitialMessage();

      if (initialMessage != null) {
        await _savePendingNotification(initialMessage.data);
      }

      _initialized = true;

      debugPrint('Push notification service initialized.');
    } catch (error) {
      debugPrint('Push notification initialization failed: $error');
    }
  }

  Future<void> _initializeLocalNotifications() async {
    if (_localNotificationsInitialized) return;

    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (response) {
        unawaited(_openLocalPayload(response.payload));
      },
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            'default',
            'YaaroX notifications',
            description: 'Activity and security notifications',
            importance: Importance.high,
          ),
        );

    _localNotificationsInitialized = true;
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    if (!_localNotificationsInitialized) return;

    try {
      final title = message.notification?.title ?? 'YaaroX activity';

      final body =
          message.notification?.body ?? 'Open YaaroX to view your update.';

      final playSound = message.data['playSound'] != 'false';
      final vibrate = message.data['vibrate'] != 'false';

      await _localNotifications.show(
        id:
            (message.data['notificationId']?.hashCode ?? title.hashCode) &
            0x7fffffff,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'default',
            'YaaroX notifications',
            channelDescription: 'Activity and security notifications',
            importance: Importance.high,
            priority: Priority.high,
            playSound: playSound,
            enableVibration: vibrate,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: playSound,
          ),
        ),
        payload: jsonEncode(message.data),
      );
    } catch (error) {
      debugPrint('Unable to show foreground notification: $error');
    }
  }

  Future<void> _openLocalPayload(String? payload) async {
    if (payload == null || payload.isEmpty) return;

    try {
      await _savePendingNotification(
        Map<String, dynamic>.from(jsonDecode(payload) as Map),
      );

      if (await AuthService.getValidToken() != null) {
        await openPendingNotification();
      }
    } catch (error) {
      debugPrint('Unable to open foreground notification: $error');
    }
  }

  Future<void> initializeAndRegister() async {
    await initialize();

    if (Firebase.apps.isEmpty || !_initialized) return;

    try {
      AuthService.onBeforeLogout = removeCurrentDeviceToken;

      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        debugPrint('Push notification permission was not granted.');
        return;
      }

      await _initializeTokenListener();

      final token = await FirebaseMessaging.instance.getToken();

      if (token != null && token.isNotEmpty) {
        await _registerToken(token);
      }

      await openPendingNotification();
    } catch (error) {
      debugPrint('Push notification setup failed: $error');
    }
  }

  Future<void> _initializeTokenListener() async {
    if (_tokenListenerInitialized) return;

    _tokenRefreshSubscription = FirebaseMessaging.instance.onTokenRefresh
        .listen(
          (token) {
            unawaited(_registerToken(token));
          },
          onError: (Object error) {
            debugPrint('FCM token refresh failed: $error');
          },
        );

    _tokenListenerInitialized = true;
  }

  Future<void> _registerToken(String token) async {
    try {
      final preferences = await SharedPreferences.getInstance();

      final savedToken = preferences.getString(_deviceTokenKey);

      if (savedToken == token) return;

      final response = await _notificationService.registerDevice(token: token);

      if (!response.success) {
        debugPrint('FCM token registration failed: ${response.error}');
        return;
      }

      await preferences.setString(_deviceTokenKey, token);

      debugPrint('FCM device token registered successfully.');
    } catch (error) {
      debugPrint('FCM token registration error: $error');
    }
  }

  Future<void> removeCurrentDeviceToken() async {
    if (Firebase.apps.isEmpty) return;

    try {
      final preferences = await SharedPreferences.getInstance();

      final token = preferences.getString(_deviceTokenKey);

      if (token == null || token.isEmpty) return;

      final response = await _notificationService.removeDevice(token);

      if (!response.success) {
        debugPrint('FCM token removal failed: ${response.error}');
        return;
      }

      await preferences.remove(_deviceTokenKey);

      debugPrint('FCM device token removed successfully.');
    } catch (error) {
      debugPrint('FCM token cleanup failed: $error');
    }
  }

  Future<void> _handleOpenedMessage(RemoteMessage message) async {
    await _savePendingNotification(message.data);

    if (await AuthService.getValidToken() != null) {
      await openPendingNotification();
    }
  }

  Future<void> _savePendingNotification(Map<String, dynamic> data) async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setString(_pendingNotificationKey, jsonEncode(data));
  }

  Future<void> openPendingNotification() async {
    final preferences = await SharedPreferences.getInstance();

    final encoded = preferences.getString(_pendingNotificationKey);

    if (encoded == null) return;

    final navigator = AuthService.navigatorKey.currentState;

    if (navigator == null) return;

    Map<String, dynamic> data;

    try {
      data = Map<String, dynamic>.from(jsonDecode(encoded) as Map);
    } catch (error) {
      await preferences.remove(_pendingNotificationKey);

      debugPrint('Invalid pending notification payload: $error');
      return;
    }

    await preferences.remove(_pendingNotificationKey);

    final notificationId = data['notificationId']?.toString();

    if (notificationId != null && notificationId.isNotEmpty) {
      data['_id'] = notificationId;
    }

    final actorId = data['senderId']?.toString();

    if (actorId != null && actorId.isNotEmpty) {
      data['fromUserId'] = {'_id': actorId};
    }

    navigator.push(
      MaterialPageRoute(
        builder: (_) => NotificationPage(initialNotification: data),
      ),
    );
  }

  void dispose() {
    unawaited(_tokenRefreshSubscription?.cancel());
    unawaited(_foregroundSubscription?.cancel());
    unawaited(_openedSubscription?.cancel());
  }
}
