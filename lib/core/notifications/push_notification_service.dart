import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';

/// Top-level background handler registered with `FirebaseMessaging.onBackgroundMessage`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (error) {
    debugPrint('Background Firebase init skipped: $error');
  }
}

/// Manages Firebase Cloud Messaging + `flutter_local_notifications` across
/// terminated, background, and foreground states.
class PushNotificationService {
  PushNotificationService({
    required this._apiClient,
  });

  static const AndroidNotificationChannel matchesChannel =
      AndroidNotificationChannel(
    'matches',
    'Matches & Sparks',
    description: 'New Campus Connect mutual matches and waves',
    importance: Importance.high,
  );

  static const AndroidNotificationChannel messagesChannel =
      AndroidNotificationChannel(
    'messages',
    'Messages & Reveals',
    description: 'Direct chat messages and mutual identity reveals',
    importance: Importance.high,
  );

  static const AndroidNotificationChannel confessionsChannel =
      AndroidNotificationChannel(
    'confessions',
    'Confessions & Guesses',
    description: 'Guess Who confession replies and guesses',
    importance: Importance.high,
  );

  final ApiClient _apiClient;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _firebaseReady = false;
  bool _initialized = false;
  String? _activeChatId;
  void Function(String route)? _onNavigateRoute;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;
  StreamSubscription<String>? _tokenRefreshSub;

  /// Tracks the currently open chat so foreground banners for that chat are suppressed.
  set activeChatId(String? chatId) {
    _activeChatId = chatId;
  }

  /// Registers the GoRouter navigation callback for deep-linking notification taps.
  set onNavigateRoute(void Function(String route)? callback) {
    _onNavigateRoute = callback;
  }

  /// Initializes local notification channels and FCM listeners (without requesting
  /// OS notification permissions on cold launch).
  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    const androidSettings = AndroidInitializationSettings('ic_stat_trashly');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        final payload = details.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final map = jsonDecode(payload) as Map<String, dynamic>;
          final route = map['route'] as String?;
          if (route != null && route.isNotEmpty) {
            _onNavigateRoute?.call(route);
          }
        } catch (_) {}
      },
    );

    final androidPlugin =
        _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(matchesChannel);
      await androidPlugin.createNotificationChannel(messagesChannel);
      await androidPlugin.createNotificationChannel(confessionsChannel);
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseReady = Firebase.apps.isNotEmpty;
    } catch (error) {
      debugPrint('Firebase unavailable (waiting for setup config): $error');
      _firebaseReady = false;
    }

    if (!_firebaseReady) return;

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
      alert: false,
      badge: true,
      sound: true,
    );

    _foregroundSub =
        FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    _openedAppSub =
        FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationRoute);

    _tokenRefreshSub =
        FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      unawaited(registerPushToken(newToken));
    });
  }

  /// Checks terminated-launch notification details and navigates if present.
  Future<void> handleInitialLaunchNotification() async {
    if (kIsWeb) return;
    try {
      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      final payload = launchDetails?.notificationResponse?.payload;
      if (launchDetails?.didNotificationLaunchApp == true &&
          payload != null &&
          payload.isNotEmpty) {
        final map = jsonDecode(payload) as Map<String, dynamic>;
        final route = map['route'] as String?;
        if (route != null && route.isNotEmpty) {
          _onNavigateRoute?.call(route);
          return;
        }
      }

      if (_firebaseReady) {
        final initialMessage =
            await FirebaseMessaging.instance.getInitialMessage();
        if (initialMessage != null) {
          _handleNotificationRoute(initialMessage);
        }
      }
    } catch (error) {
      debugPrint('Failed to inspect initial notification: $error');
    }
  }

  /// Contextually requests OS push permission (called after login/onboarding)
  /// and registers the FCM token with `POST /users/me/devices`.
  Future<void> requestPermissionAndRegisterToken() async {
    if (kIsWeb || !_firebaseReady) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return;
      }

      if (Platform.isAndroid) {
        final androidPlugin =
            _localNotifications.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
      }

      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await registerPushToken(token);
      }
    } catch (error) {
      debugPrint('Contextual push permission/token registration failed: $error');
    }
  }

  Future<void> registerPushToken(String pushToken) async {
    if (pushToken.isEmpty) return;
    final platform = Platform.isIOS ? 'ios' : 'android';
    try {
      await _apiClient.postJson(
        '/users/me/devices',
        data: <String, dynamic>{
          'platform': platform,
          'push_token': pushToken,
        },
      );
    } catch (error) {
      debugPrint('Device token registration failed: $error');
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final chatId = message.data['chat_id'] as String?;
    if (chatId != null && chatId.isNotEmpty && chatId == _activeChatId) {
      // Suppress notification banner when already viewing this chat; WebSocket updates live.
      return;
    }

    final notification = message.notification;
    final title = notification?.title ??
        (message.data['title'] as String?) ??
        'Trashly';
    final body =
        notification?.body ?? (message.data['body'] as String?) ?? '';
    if (title.isEmpty && body.isEmpty) return;

    final channelId = _resolveChannelId(message.data['channel_id'] as String?);
    final channelName = switch (channelId) {
      'matches' => matchesChannel.name,
      'confessions' => confessionsChannel.name,
      _ => messagesChannel.name,
    };

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        icon: 'ic_stat_trashly',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    unawaited(
      _localNotifications.show(
        message.hashCode,
        title,
        body,
        details,
        payload: jsonEncode(message.data),
      ),
    );
  }

  String _resolveChannelId(String? raw) {
    return switch (raw) {
      'matches' => matchesChannel.id,
      'confessions' => confessionsChannel.id,
      _ => messagesChannel.id,
    };
  }

  void _handleNotificationRoute(RemoteMessage message) {
    final route = message.data['route'] as String?;
    if (route != null && route.isNotEmpty) {
      _onNavigateRoute?.call(route);
    }
  }

  void dispose() {
    unawaited(_foregroundSub?.cancel());
    unawaited(_openedAppSub?.cancel());
    unawaited(_tokenRefreshSub?.cancel());
  }
}

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final service = PushNotificationService(apiClient: apiClient);
  ref.onDispose(service.dispose);
  return service;
});
