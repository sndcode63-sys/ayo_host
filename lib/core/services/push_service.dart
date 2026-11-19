import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../data/services/auth_service.dart';
import '../../data/services/notification_service.dart';
import 'logger_service.dart';
import 'toast_service.dart';

const String _kHighImportanceChannelId = 'ayo_high_importance_channel';
const String _kHighImportanceChannelName = 'AYO High Importance Notifications';
const String _kHighImportanceChannelDesc = 'Critical booking, handover, trip, and payout alerts';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
  debugPrint('Handling background/killed FCM message: ${message.messageId}');

  try {
    // If message does not have a display notification payload (data-only FCM message),
    // Android will not show it automatically. We must display it via FlutterLocalNotificationsPlugin:
    if (message.notification == null) {
      final title = message.data['title']?.toString() ?? 'AYO Host';
      final body = message.data['body']?.toString() ?? message.data['message']?.toString() ?? '';
      if (title.isNotEmpty || body.isNotEmpty) {
        final localNotifs = FlutterLocalNotificationsPlugin();
        const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
        const iosInit = DarwinInitializationSettings();
        await localNotifs.initialize(
          settings: const InitializationSettings(android: androidInit, iOS: iosInit),
        );
        const androidDetails = AndroidNotificationDetails(
          _kHighImportanceChannelId,
          _kHighImportanceChannelName,
          channelDescription: _kHighImportanceChannelDesc,
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          icon: '@mipmap/ic_launcher',
        );
        await localNotifs.show(
          id: message.messageId.hashCode,
          title: title,
          body: body,
          notificationDetails: const NotificationDetails(android: androidDetails),
          payload: message.data['type']?.toString() ?? message.data.toString(),
        );
      }
    }
  } catch (e) {
    debugPrint('Error in background notification display: $e');
  }
}

/// Firebase Cloud Messaging + Local Notifications:
/// Handles device notifications, foreground alerts, background/killed state delivery, and token sync.
class PushService {
  PushService._();

  static bool _started = false;
  static String? currentToken;
  static final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  /// Trigger sound + haptic feedback alert for notification
  static void playAlertSound() {
    try {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  /// Get cached FCM token or fetch fresh
  static Future<String?> getOrFetchToken() async {
    if (currentToken != null && currentToken!.isNotEmpty) return currentToken;
    try {
      currentToken = await FirebaseMessaging.instance.getToken();
      return currentToken;
    } catch (e) {
      LoggerService.info('Could not fetch FCM token: $e');
      return null;
    }
  }

  /// Syncs current FCM token to AYO Backend if user is logged in.
  /// POST /api/v1/notifications/fcm-token
  static Future<void> syncTokenWithBackend() async {
    try {
      final token = await getOrFetchToken();
      if (token == null || token.isEmpty) return;

      final isAuthed = await AuthService.isAuthenticated();
      if (!isAuthed) {
        LoggerService.info('No active host session yet; FCM token cached for post-login sync.');
        return;
      }

      await NotificationService.syncFcmToken(
        token: token,
        platform: Platform.isIOS ? 'IOS' : 'ANDROID',
        appVersion: '1.0.4',
      );
    } catch (e) {
      LoggerService.warning('Failed to sync FCM token with backend: $e');
    }
  }

  /// Deactivates FCM registration token on user logout.
  /// DELETE /api/v1/notifications/fcm-token
  static Future<void> deactivateTokenOnBackend() async {
    try {
      final token = currentToken ?? await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await NotificationService.deactivateFcmToken(token);
      }
    } catch (e) {
      LoggerService.warning('Failed to deactivate FCM token on logout: $e');
    }
  }

  /// Show a system-level Android/iOS notification banner (heads-up)
  static Future<void> showLocalNotification({
    required String title,
    required String body,
    String? payload,
    int? id,
  }) async {
    try {
      playAlertSound();
      final notifId = id ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000).toInt();

      const androidDetails = AndroidNotificationDetails(
        _kHighImportanceChannelId,
        _kHighImportanceChannelName,
        channelDescription: _kHighImportanceChannelDesc,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        icon: '@mipmap/ic_launcher',
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _localNotifications.show(
        id: notifId,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: payload,
      );
    } catch (e) {
      LoggerService.info('Local notification display note: $e');
    }
  }

  /// Called whenever a push arrives or is opened, so the unread badge can refresh.
  static void Function()? onActivity;

  /// Called when user taps a push notification in the system tray.
  static void Function(String? payload)? onNotificationTapped;

  static Future<void> init() async {
    if (_started) {
      // Re-trigger token sync if session became active
      await syncTokenWithBackend();
      return;
    }
    _started = true;
    try {
      // 1. Initialize local notification plugin for Android & iOS
      try {
        const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
        const iosInit = DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
          defaultPresentAlert: true,
          defaultPresentBadge: true,
          defaultPresentSound: true,
        );
        const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);
        await _localNotifications.initialize(
          settings: initSettings,
          onDidReceiveNotificationResponse: (details) {
            onActivity?.call();
            onNotificationTapped?.call(details.payload);
          },
        );

        // Create Android High-Importance Channel (Importance.max, Sound + Vibration)
        final androidPlugin = _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        if (androidPlugin != null) {
          await androidPlugin.createNotificationChannel(
            const AndroidNotificationChannel(
              _kHighImportanceChannelId,
              _kHighImportanceChannelName,
              description: _kHighImportanceChannelDesc,
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
          );
          // Android 13+ Notification Permission Prompt
          await androidPlugin.requestNotificationsPermission();
        }
      } catch (e) {
        LoggerService.info('Local notification setup notice: $e');
      }

      // 2. Setup Firebase Cloud Messaging permissions for iOS & Android
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
        criticalAlert: true,
      );

      // iOS Foreground display options
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Register background handler for killed/background states
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // 3. Fetch token and sync with backend
      currentToken = await messaging.getToken();
      await syncTokenWithBackend();

      // Listen for token refreshes
      messaging.onTokenRefresh.listen((t) async {
        currentToken = t;
        await syncTokenWithBackend();
      });

      // 4. Foreground FCM listener -> trigger local heads-up notification!
      FirebaseMessaging.onMessage.listen((msg) {
        final n = msg.notification;
        final title = n?.title ?? msg.data['title']?.toString() ?? 'AYO Host';
        final body = n?.body ?? msg.data['body']?.toString() ?? '';

        showLocalNotification(
          title: title,
          body: body,
          payload: msg.data['type']?.toString() ?? msg.data.toString(),
        );

        final text = [title, body].where((e) => e.trim().isNotEmpty).join(' · ');
        if (text.isNotEmpty) {
          ToastService.showInfo(text);
        }
        onActivity?.call();
      });

      // 5. Handle notification open when app was in background or killed state
      FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        onActivity?.call();
        final payload = msg.data['type']?.toString() ?? msg.data.toString();
        onNotificationTapped?.call(payload);
      });

      // Check if app was opened directly from a terminated/killed state notification
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        final payload = initialMessage.data['type']?.toString() ?? initialMessage.data.toString();
        onNotificationTapped?.call(payload);
      }
    } catch (e) {
      _started = false;
      LoggerService.error('Push init failed', error: e);
    }
  }
}
