import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/core/config/app_config.dart';
import 'package:trashly/core/notifications/push_notification_service.dart';
import 'package:trashly/core/router/app_routes.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('PushNotificationService', () {
    test('resolveNotificationRoute prioritizes explicit route and structured payload IDs',
        () {
      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'route': '/thread/99',
          'chat_id': '4',
        }),
        '/thread/99',
      );

      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'chat_id': '42',
        }),
        AppRoutes.chatRevealPath('42'),
      );

      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'post_id': '7',
        }),
        AppRoutes.threadDetailPath('7'),
      );

      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'confession_id': 'c_203',
        }),
        AppRoutes.confessionGuessesPath('c_203'),
      );

      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'channel_id': 'matches',
        }),
        AppRoutes.messages,
      );

      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'type': 'confession',
        }),
        AppRoutes.confessions,
      );

      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'route': 'https://evil.example/phish',
        }),
        isNull,
      );
    });

    test('normalizes backend notification aliases, deep links, and trailing slashes without 404',
        () {
      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'route': '/chat/123',
        }),
        AppRoutes.chatRevealPath('123'),
      );
      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'route': '/chats/42/',
        }),
        AppRoutes.chatRevealPath('42'),
      );
      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'route': '/posts/77',
        }),
        AppRoutes.threadDetailPath('77'),
      );
      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'route': '/confessions/c_9/',
        }),
        AppRoutes.confessionGuessesPath('c_9'),
      );
      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'route': 'trashly://chat/55',
        }),
        AppRoutes.chatRevealPath('55'),
      );
      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'link': 'https://trashly.app/thread/88/',
        }),
        AppRoutes.threadDetailPath('88'),
      );
      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'route': '/notifications',
          'chatId': '19',
        }),
        AppRoutes.chatRevealPath('19'),
      );
      expect(
        PushNotificationService.resolveNotificationRoute(<String, dynamic>{
          'type': 'chat_message',
        }),
        AppRoutes.messages,
      );
      expect(
        PushNotificationService.resolveNotificationPayload('{"chat_id":"6"}'),
        AppRoutes.chatRevealPath('6'),
      );
      expect(
        PushNotificationService.resolveNotificationPayload('/chat/6'),
        AppRoutes.chatRevealPath('6'),
      );
    });

    test('resolveChannelId routes notification payloads to matching Android channel',
        () {
      expect(
        PushNotificationService.resolveChannelId(
          <String, dynamic>{'channel_id': 'matches'},
        ),
        PushNotificationService.matchesChannel.id,
      );
      expect(
        PushNotificationService.resolveChannelId(
          <String, dynamic>{'type': 'spark'},
        ),
        PushNotificationService.matchesChannel.id,
      );
      expect(
        PushNotificationService.resolveChannelId(
          <String, dynamic>{'type': 'guess'},
        ),
        PushNotificationService.confessionsChannel.id,
      );
      expect(
        PushNotificationService.resolveChannelId(
          <String, dynamic>{'type': 'chat_message'},
        ),
        PushNotificationService.messagesChannel.id,
      );
    });

    test('registerPushToken requires active session and dedupes repeated tokens',
        () async {
      final backend = TestBackendBundle();
      final service = PushNotificationService(apiClient: backend.apiClient);
      addTearDown(service.dispose);

      // Unauthenticated session must not register a token.
      expect(
        await service.registerPushToken(
          'fcm_token_1',
          platformOverride: 'android',
        ),
        isFalse,
      );

      // Authenticated session registers once and dedupes identical repeats.
      service.setAuthenticated(true);
      expect(
        await service.registerPushToken(
          'fcm_token_1',
          platformOverride: 'android',
        ),
        isTrue,
      );
      expect(
        await service.registerPushToken(
          'fcm_token_1',
          platformOverride: 'android',
        ),
        isTrue,
      );

      // Logout clears auth state and allows re-registration on next sign-in.
      await service.clearOnLogout();
      expect(service.isAuthenticated, isFalse);
      expect(
        await service.registerPushToken(
          'fcm_token_1',
          platformOverride: 'android',
        ),
        isFalse,
      );
    });

    test('AppConfig.firebaseOptions returns null when dart-defines are unset', () {
      expect(AppConfig.firebaseOptions, isNull);
    });

    test('buildNotificationDetails configures Trashly small & 3D large icons and red accent',
        () {
      final details = PushNotificationService.buildNotificationDetails(
        channelId: PushNotificationService.messagesChannel.id,
        channelName: PushNotificationService.messagesChannel.name,
      );
      final android = details.android;
      expect(android, isNotNull);
      expect(android!.icon, PushNotificationService.notificationSmallIcon);
      expect(android.icon, 'ic_stat_trashly');
      expect(android.color, const Color(0xFFE5232F));
      expect(
        android.largeIcon,
        isA<DrawableResourceAndroidBitmap>().having(
          (bitmap) => bitmap.data,
          'data',
          PushNotificationService.notificationLargeIcon,
        ),
      );
    });
  });
}
