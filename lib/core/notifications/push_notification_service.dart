import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';
import '../router/app_routes.dart';

/// Top-level background handler registered with `FirebaseMessaging.onBackgroundMessage`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      final options = AppConfig.firebaseOptions;
      if (options != null) {
        await Firebase.initializeApp(options: options);
      } else {
        await Firebase.initializeApp();
      }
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
    description: 'New Campus Connect mutual matches and requests',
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
  bool _localNotificationsReady = false;
  bool _initialized = false;

  bool get _supportsLocalNotifications =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  bool _authenticated = false;
  String? _lastRegisteredToken;
  String? _inFlightToken;
  Future<bool>? _inFlightRegisterFuture;
  Future<void>? _inFlightPermissionFuture;
  String? _activeChatId;
  String? _pendingRoute;
  void Function(String route)? _onNavigateRoute;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;
  StreamSubscription<String>? _tokenRefreshSub;

  /// Whether Firebase initialized cleanly (via `google-services.json` or `--dart-define`).
  bool get isFirebaseReady => _firebaseReady;

  /// Whether the service currently accepts token registrations for an active session.
  bool get isAuthenticated => _authenticated;

  /// Tracks the currently open chat so foreground banners for that chat are suppressed.
  set activeChatId(String? chatId) {
    _activeChatId = chatId;
  }

  /// Registers the GoRouter navigation callback for deep-linking notification taps.
  set onNavigateRoute(void Function(String route)? callback) {
    _onNavigateRoute = callback;
    _flushPendingRoute();
  }

  /// Resolves an app route from an FCM `data` payload.
  ///
  /// Supports explicit `route` (starting with `/`) as well as structured payload
  /// keys (`chat_id`, `post_id`/`thread_id`, `confession_id`, `channel_id`, `type`).
  static String? resolveNotificationRoute(Map<String, dynamic> data) {
    final explicitRoute = data['route']?.toString().trim();
    if (explicitRoute != null && explicitRoute.startsWith('/')) {
      return explicitRoute;
    }

    final chatId = data['chat_id']?.toString().trim();
    if (chatId != null && chatId.isNotEmpty) {
      return AppRoutes.chatRevealPath(chatId);
    }

    final postId =
        (data['post_id'] ?? data['thread_id'])?.toString().trim();
    if (postId != null && postId.isNotEmpty) {
      return AppRoutes.threadDetailPath(postId);
    }

    final confessionId = data['confession_id']?.toString().trim();
    if (confessionId != null && confessionId.isNotEmpty) {
      return AppRoutes.confessionGuessesPath(confessionId);
    }

    final channelId = data['channel_id']?.toString().trim().toLowerCase();
    final type = data['type']?.toString().trim().toLowerCase();
    if (channelId == 'matches' ||
        type == 'match' ||
        type == 'spark' ||
        type == 'request') {
      return type == 'request' ? AppRoutes.connectRequests : AppRoutes.messages;
    }
    if (channelId == 'confessions' ||
        type == 'confession' ||
        type == 'guess') {
      return AppRoutes.confessions;
    }
    if (channelId == 'messages' || type == 'message' || type == 'reveal') {
      return AppRoutes.messages;
    }
    return null;
  }

  static const String notificationSmallIcon = 'ic_stat_trashly';
  static const String notificationLargeIcon = 'ic_notification_trashly_3d';
  static const Color notificationAccentColor = Color(0xFFE5232F);

  /// Builds platform notification details featuring the Trashly mascot icons
  /// and red accent color.
  static NotificationDetails buildNotificationDetails({
    required String channelId,
    required String channelName,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        icon: notificationSmallIcon,
        color: notificationAccentColor,
        largeIcon: const DrawableResourceAndroidBitmap(notificationLargeIcon),
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  /// Resolves the Android notification channel id from `channel_id` or `type`.
  static String resolveChannelId(Map<String, dynamic> data) {
    final rawChannel = data['channel_id']?.toString().trim().toLowerCase();
    if (rawChannel == matchesChannel.id) return matchesChannel.id;
    if (rawChannel == confessionsChannel.id) return confessionsChannel.id;
    if (rawChannel == messagesChannel.id) return messagesChannel.id;

    final type = data['type']?.toString().trim().toLowerCase();
    if (type == 'match' || type == 'spark' || type == 'wave') {
      return matchesChannel.id;
    }
    if (type == 'confession' || type == 'guess') {
      return confessionsChannel.id;
    }
    return messagesChannel.id;
  }

  /// Initializes local notification channels and FCM listeners (without requesting
  /// OS notification permissions on cold launch).
  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    if (_supportsLocalNotifications) {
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

      try {
        final didInitialize = await _localNotifications.initialize(
          settings: initSettings,
          onDidReceiveNotificationResponse: (details) {
            final payload = details.payload;
            if (payload == null || payload.isEmpty) return;
            try {
              final map = jsonDecode(payload) as Map<String, dynamic>;
              final route = resolveNotificationRoute(map);
              if (route != null && route.isNotEmpty) {
                _dispatchRoute(route);
              }
            } catch (_) {}
          },
        );
        _localNotificationsReady = didInitialize ?? true;

        final androidPlugin =
            _localNotifications.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        if (androidPlugin != null) {
          await androidPlugin.createNotificationChannel(matchesChannel);
          await androidPlugin.createNotificationChannel(messagesChannel);
          await androidPlugin.createNotificationChannel(confessionsChannel);
        }
      } catch (error) {
        _localNotificationsReady = false;
        debugPrint('Local notifications initialization skipped: $error');
      }
    }

    try {
      if (Firebase.apps.isEmpty) {
        final options = AppConfig.firebaseOptions;
        if (options != null) {
          await Firebase.initializeApp(options: options);
        } else {
          await Firebase.initializeApp();
        }
      }
      _firebaseReady = Firebase.apps.isNotEmpty;
    } catch (error) {
      debugPrint(
        'Firebase unavailable (add android/app/google-services.json or FIREBASE_* dart-defines): $error',
      );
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

    // Keep standard FCM registration tokens until backend /users/me/devices
    // migrates from FCM tokens to Firebase Installation IDs (FID).
    _tokenRefreshSub =
        // ignore: deprecated_member_use
        FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      if (_authenticated) {
        unawaited(registerPushToken(newToken));
      }
    });
  }

  /// Checks terminated-launch notification details and navigates if present.
  Future<void> handleInitialLaunchNotification() async {
    if (kIsWeb) return;
    try {
      if (_localNotificationsReady && _supportsLocalNotifications) {
        final launchDetails =
            await _localNotifications.getNotificationAppLaunchDetails();
        final payload = launchDetails?.notificationResponse?.payload;
        if (launchDetails?.didNotificationLaunchApp == true &&
            payload != null &&
            payload.isNotEmpty) {
          final map = jsonDecode(payload) as Map<String, dynamic>;
          final route = resolveNotificationRoute(map);
          if (route != null && route.isNotEmpty) {
            _dispatchRoute(route);
            return;
          }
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

  /// Marks whether a user session is active for push token sync.
  void setAuthenticated(bool authenticated) {
    _authenticated = authenticated;
    if (!authenticated) {
      _lastRegisteredToken = null;
      _inFlightToken = null;
      _inFlightRegisterFuture = null;
      _inFlightPermissionFuture = null;
      _activeChatId = null;
    }
  }

  /// Contextually requests OS push permission (called after login/onboarding)
  /// and registers the FCM token with `POST /users/me/devices`.
  Future<void> requestPermissionAndRegisterToken() {
    setAuthenticated(true);
    final active = _inFlightPermissionFuture;
    if (active != null) return active;

    final future = _runRequestPermissionAndRegisterToken().whenComplete(() {
      _inFlightPermissionFuture = null;
    });
    _inFlightPermissionFuture = future;
    return future;
  }

  Future<void> _runRequestPermissionAndRegisterToken() async {
    if (kIsWeb || !_firebaseReady) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (!_authenticated ||
          settings.authorizationStatus == AuthorizationStatus.denied) {
        return;
      }

      if (_localNotificationsReady && Platform.isAndroid) {
        final androidPlugin =
            _localNotifications.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
      }

      if (!_authenticated) return;
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await registerPushToken(token);
      }
    } catch (error) {
      debugPrint('Contextual push permission/token registration failed: $error');
    }
  }

  /// Registers [pushToken] via `POST /users/me/devices` when authenticated.
  Future<bool> registerPushToken(
    String pushToken, {
    String? platformOverride,
    bool force = false,
  }) async {
    final trimmed = pushToken.trim();
    if (!_authenticated || trimmed.isEmpty) return false;
    if (!force && _lastRegisteredToken == trimmed) return true;
    if (!force &&
        _inFlightToken == trimmed &&
        _inFlightRegisterFuture != null) {
      return _inFlightRegisterFuture!;
    }

    final platform =
        platformOverride ?? (!kIsWeb && Platform.isIOS ? 'ios' : 'android');
    final future = () async {
      try {
        await _apiClient.postJson(
          '/users/me/devices',
          data: <String, dynamic>{
            'platform': platform,
            'push_token': trimmed,
          },
        );
        if (!_authenticated) return false;
        _lastRegisteredToken = trimmed;
        return true;
      } catch (error) {
        debugPrint('Device token registration failed: $error');
        return false;
      } finally {
        if (_inFlightToken == trimmed) {
          _inFlightToken = null;
          _inFlightRegisterFuture = null;
        }
      }
    }();

    _inFlightToken = trimmed;
    _inFlightRegisterFuture = future;
    return future;
  }

  /// Revokes local FCM registration state when the user logs out so the signed-out
  /// account does not continue receiving pushes on this device.
  Future<void> clearOnLogout() async {
    setAuthenticated(false);
    if (kIsWeb || !_firebaseReady) return;
    try {
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
    } catch (error) {
      debugPrint('FCM token deletion on logout skipped: $error');
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final chatId = message.data['chat_id']?.toString();
    if (chatId != null && chatId.isNotEmpty && chatId == _activeChatId) {
      // Suppress notification banner when already viewing this chat; WebSocket updates live.
      return;
    }

    final notification = message.notification;
    final title = notification?.title ??
        (message.data['title']?.toString()) ??
        'Trashly';
    final body =
        notification?.body ?? (message.data['body']?.toString()) ?? '';
    if (title.isEmpty && body.isEmpty) return;

    final channelId = resolveChannelId(message.data);
    final channelName = switch (channelId) {
      'matches' => matchesChannel.name,
      'confessions' => confessionsChannel.name,
      _ => messagesChannel.name,
    };

    final details = buildNotificationDetails(
      channelId: channelId,
      channelName: channelName,
    );

    if (!_localNotificationsReady || !_supportsLocalNotifications) return;

    unawaited(
      _localNotifications.show(
        id: message.hashCode,
        title: title,
        body: body,
        notificationDetails: details,
        payload: jsonEncode(message.data),
      ),
    );
  }

  void _handleNotificationRoute(RemoteMessage message) {
    final route = resolveNotificationRoute(message.data);
    if (route != null && route.isNotEmpty) {
      _dispatchRoute(route);
    }
  }

  void _dispatchRoute(String route) {
    final handler = _onNavigateRoute;
    if (handler == null) {
      _pendingRoute = route;
      return;
    }
    handler(route);
  }

  void _flushPendingRoute() {
    final route = _pendingRoute;
    final handler = _onNavigateRoute;
    if (route != null && handler != null) {
      _pendingRoute = null;
      handler(route);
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
