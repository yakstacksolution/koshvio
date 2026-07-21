import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:unique_device_identifier/unique_device_identifier.dart';

/// Background message handler. Must be a top-level / static function annotated
/// with `vm:entry-point` so it survives tree-shaking and can run in a separate
/// isolate. FCM shows the system notification automatically for `notification`
/// payloads, so there is nothing to do here beyond existing.
@pragma('vm:entry-point')
Future<void> fcmBackgroundHandler(RemoteMessage message) async {
  // Intentionally empty: notifications with a `notification` block are rendered
  // by the OS. Data-only handling could be added here if needed later.
}

/// Handles FCM setup, foreground display, and per-device token registration.
///
/// Tokens are stored at `users/{uid}/fcm_tokens/{deviceId}` — one document per
/// physical device (keyed by a stable device id) — mirroring the existing
/// `users/{uid}/business_memberships` subcollection pattern.
class FcmService {
  FcmService({
    required this.firestore,
    required this.messaging,
    FlutterLocalNotificationsPlugin? localNotifications,
  }) : _local = localNotifications ?? FlutterLocalNotificationsPlugin();

  final FirebaseFirestore firestore;
  final FirebaseMessaging messaging;
  final FlutterLocalNotificationsPlugin _local;

  static const _channelId = 'koshvio_alerts';
  static const _channelName = 'Koshvio alerts';
  static const _channelDescription =
      'Stock alerts and daily reports from Koshvio';

  bool _initialized = false;
  String? _deviceId;

  /// One-time setup: permissions, the Android channel, and foreground display.
  /// Safe to call multiple times. Wrapped so a plugin/platform failure never
  /// crashes app startup (e.g. a stale binary after adding the plugin).
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await messaging.requestPermission();

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings();
      await _local.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
      );

      // Register the channel that AndroidManifest points at as the default.
      const channel = AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.high,
      );
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);

      // iOS shows notifications in foreground natively; Android needs us to
      // render them via flutter_local_notifications.
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      FirebaseMessaging.onMessage.listen(_showForeground);
    } catch (e) {
      // Allow app startup to continue; most often a MissingPluginException from
      // a hot restart before a full rebuild picked up the new plugin.
      _initialized = false;
      debugPrint('FcmService.init failed (continuing without FCM): $e');
    }
  }

  void _showForeground(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;
    _local.show(
      notification.hashCode,
      notification.title,
      notification.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: message.data.isEmpty ? null : message.data.toString(),
    );
  }

  Future<String> _resolveDeviceId() async {
    if (_deviceId != null) return _deviceId!;
    String? id;
    try {
      id = await UniqueDeviceIdentifier.getUniqueIdentifier();
    } catch (_) {
      id = null;
    }
    // Fall back to the FCM token itself as a last-resort stable-ish key so we
    // never write to an empty document id.
    _deviceId = (id == null || id.isEmpty)
        ? (await messaging.getToken() ?? 'unknown_device')
        : id;
    return _deviceId!;
  }

  DocumentReference<Map<String, dynamic>> _tokenDoc(String uid, String device) =>
      firestore
          .collection('users')
          .doc(uid)
          .collection('fcm_tokens')
          .doc(device);

  /// Registers this device's FCM token under the signed-in user and keeps it
  /// fresh via [FirebaseMessaging.onTokenRefresh].
  Future<void> registerTokenForUser(String uid) async {
    try {
      await init();
      final token = await messaging.getToken();
      if (token == null || token.isEmpty) return;
      await _writeToken(uid, token);

      messaging.onTokenRefresh.listen((newToken) {
        _writeToken(uid, newToken);
      });
    } catch (e) {
      debugPrint('FcmService.registerTokenForUser failed: $e');
    }
  }

  Future<void> _writeToken(String uid, String token) async {
    final device = await _resolveDeviceId();
    await _tokenDoc(uid, device).set({
      'token': token,
      'device_id': device,
      'platform': Platform.isIOS ? 'ios' : 'android',
      'active': true,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Removes this device's token on logout so the user stops receiving pushes
  /// here (other devices keep theirs).
  Future<void> removeTokenForCurrentDevice(String uid) async {
    try {
      final device = await _resolveDeviceId();
      await _tokenDoc(uid, device).delete();
      await messaging.deleteToken();
    } catch (e) {
      debugPrint('FcmService.removeTokenForCurrentDevice failed: $e');
    }
  }
}
