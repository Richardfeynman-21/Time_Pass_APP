import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';
import '../demo/demo_realtime_service.dart';
import '../storage/token_storage.dart';

/// Parsed server-to-client WebSocket event from `WS /ws/realtime`.
class RealtimeEvent {
  const RealtimeEvent({
    required this.type,
    required this.payload,
  });

  final String type;
  final Map<String, dynamic> payload;
}

/// Manages `WS /ws/realtime?token=<access_token>` with exponential backoff,
/// Ping/Pong keepalive, app-lifecycle reconnect, and debounced typing events.
class RealtimeService with WidgetsBindingObserver {
  RealtimeService({
    required this._tokenStorage,
    String? wsBaseUrl,
  }) : _wsBaseUrl = wsBaseUrl ?? AppConfig.wsBaseUrl {
    WidgetsBinding.instance.addObserver(this);
  }

  final TokenStorage _tokenStorage;
  final String _wsBaseUrl;

  final StreamController<RealtimeEvent> _eventController =
      StreamController<RealtimeEvent>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _keepaliveTimer;
  Timer? _reconnectTimer;
  final Map<String, Timer> _typingStopTimers = <String, Timer>{};
  final Set<String> _activeTypingChats = <String>{};

  bool _shouldStayConnected = false;
  bool _isConnecting = false;
  bool _disposed = false;
  int _reconnectAttempt = 0;

  Stream<RealtimeEvent> get events => _eventController.stream;

  bool get isConnected => _channel != null;

  /// Connects (or ensures connection) using the stored access token.
  Future<void> connect([String? accessTokenOverride]) async {
    if (_disposed) return;
    _shouldStayConnected = true;
    await _openSocket(accessTokenOverride);
  }

  Future<void> _openSocket([String? accessTokenOverride]) async {
    if (_disposed || !_shouldStayConnected || _isConnecting) return;
    if (_channel != null) return;

    _isConnecting = true;
    try {
      final token =
          accessTokenOverride ?? await _tokenStorage.readAccessToken();
      if (token == null || token.isEmpty) {
        _isConnecting = false;
        return;
      }

      final uri = Uri.parse(_wsBaseUrl).replace(
        queryParameters: <String, String>{'token': token},
      );

      final channel = WebSocketChannel.connect(uri);
      await channel.ready;

      if (_disposed || !_shouldStayConnected) {
        unawaited(channel.sink.close());
        return;
      }

      _channel = channel;
      _reconnectAttempt = 0;
      _startKeepalive();

      _subscription = channel.stream.listen(
        _onRawMessage,
        onError: (_) => _handleDisconnect(),
        onDone: _handleDisconnect,
        cancelOnError: true,
      );
    } catch (_) {
      _handleDisconnect();
    } finally {
      _isConnecting = false;
    }
  }

  void _onRawMessage(dynamic raw) {
    if (raw is! String || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final type =
          (decoded['type'] as String?) ?? (decoded['event'] as String?) ?? '';
      if (type.isEmpty || type == 'pong') return;
      final payload = (decoded['payload'] as Map<String, dynamic>?) ??
          (decoded['data'] as Map<String, dynamic>?) ??
          decoded;
      _eventController.add(RealtimeEvent(type: type, payload: payload));
    } catch (_) {
      // Ignore malformed frames cleanly.
    }
  }

  void _startKeepalive() {
    _keepaliveTimer?.cancel();
    _keepaliveTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      _sendRaw(<String, dynamic>{'type': 'ping'});
    });
  }

  void _handleDisconnect() {
    _keepaliveTimer?.cancel();
    _keepaliveTimer = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _channel = null;

    if (_disposed || !_shouldStayConnected) return;
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    final exponent = math.min(_reconnectAttempt, 5);
    final delaySeconds = math.min(30, math.pow(2, exponent).toInt());
    _reconnectAttempt += 1;
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      unawaited(_openSocket());
    });
  }

  /// Sends debounced `typing.start` and schedules `typing.stop` after idle.
  void notifyTyping(String chatId) {
    if (!_shouldStayConnected) return;
    if (_activeTypingChats.add(chatId)) {
      _sendRaw(<String, dynamic>{
        'type': 'typing.start',
        'chat_id': chatId,
      });
    }
    _typingStopTimers[chatId]?.cancel();
    _typingStopTimers[chatId] = Timer(const Duration(seconds: 3), () {
      stopTyping(chatId);
    });
  }

  void stopTyping(String chatId) {
    _typingStopTimers.remove(chatId)?.cancel();
    if (_activeTypingChats.remove(chatId)) {
      _sendRaw(<String, dynamic>{
        'type': 'typing.stop',
        'chat_id': chatId,
      });
    }
  }

  /// Sends a live `chat.read` receipt over the WebSocket when connected.
  void notifyChatRead(String chatId, {String? lastReadMessageId}) {
    if (!_shouldStayConnected || _channel == null) return;
    _sendRaw(<String, dynamic>{
      'type': 'chat.read',
      'chat_id': chatId,
      if (lastReadMessageId != null && lastReadMessageId.isNotEmpty)
        'last_read_message_id': lastReadMessageId,
    });
  }

  void _sendRaw(Map<String, dynamic> data) {
    final channel = _channel;
    if (channel == null) return;
    try {
      channel.sink.add(jsonEncode(data));
    } catch (_) {
      _handleDisconnect();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_shouldStayConnected && _channel == null) {
        _reconnectTimer?.cancel();
        _reconnectAttempt = 0;
        unawaited(_openSocket());
      }
      return;
    }

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // Disconnect when the user leaves the app so server presence reflects
      // that this client is no longer active in the app.
      unawaited(_closeActiveSocket());
    }
  }

  Future<void> _closeActiveSocket() async {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _keepaliveTimer?.cancel();
    _keepaliveTimer = null;
    for (final chatId in _activeTypingChats.toList(growable: false)) {
      stopTyping(chatId);
    }
    for (final timer in _typingStopTimers.values) {
      timer.cancel();
    }
    _typingStopTimers.clear();
    _activeTypingChats.clear();
    await _subscription?.cancel();
    _subscription = null;
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      await channel.sink.close();
    }
  }

  /// Cleanly disconnects the socket on logout/delete.
  Future<void> disconnect() async {
    _shouldStayConnected = false;
    await _closeActiveSocket();
  }

  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(disconnect());
    unawaited(_eventController.close());
  }
}

final realtimeServiceProvider = Provider<RealtimeService>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  final service = AppConfig.demoAuthMode
      ? DemoRealtimeService(tokenStorage: storage)
      : RealtimeService(tokenStorage: storage);
  ref.onDispose(service.dispose);
  return service;
});
