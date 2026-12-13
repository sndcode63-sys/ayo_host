import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../data/services/auth_service.dart';
import '../../data/services/notification_service.dart';
import 'logger_service.dart';
import 'toast_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
  debugPrint('Handling background/killed FCM message: ${message.messageId}');
}

/// Pure Firebase Cloud Messaging (FCM) service:
/// Handles device permissions, FCM token sync/deactivation, foreground alerts,
/// and background/killed notification tap routing.
class PushService {
  PushService._();

  static bool _started = false;
  static String? currentToken;

  /// Trigger sound + haptic feedback alert for incoming foreground push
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

  /// Called whenever a push arrives or is opened, so notifications & unread badge refresh.
  static void Function()? onActivity;

  /// Called when user taps a push notification in the system tray.
  static void Function(String? payload)? onNotificationTapped;

  static Future<void> init() async {
    if (_started) {
      await syncTokenWithBackend();
      return;
    }
    _started = true;
    try {
      // 1. Setup Firebase Cloud Messaging permissions (Android 13+ & iOS)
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

      // 2. Fetch token and sync with backend
      currentToken = await messaging.getToken();
      await syncTokenWithBackend();

      // Listen for token refreshes
      messaging.onTokenRefresh.listen((t) async {
        currentToken = t;
        await syncTokenWithBackend();
      });

      // 3. Foreground FCM listener -> in-app toast, sound, and unread badge sync
      FirebaseMessaging.onMessage.listen((msg) {
        final n = msg.notification;
        final title = n?.title ?? msg.data['title']?.toString() ?? 'AYO Host';
        final body = n?.body ?? msg.data['body']?.toString() ?? '';

        playAlertSound();
        final text = [title, body].where((e) => e.trim().isNotEmpty).join(' · ');
        if (text.isNotEmpty) {
          ToastService.showInfo(text);
        }
        onActivity?.call();
      });

      // 4. Handle notification open when app was in background or killed state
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
