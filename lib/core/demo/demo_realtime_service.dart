import 'dart:async';

import '../network/realtime_service.dart';

/// Offline no-op [RealtimeService] for `--dart-define=DEMO_AUTH=true` and tests.
class DemoRealtimeService extends RealtimeService {
  DemoRealtimeService({required super.tokenStorage});

  final StreamController<RealtimeEvent> _controller =
      StreamController<RealtimeEvent>.broadcast();

  bool connected = false;
  final List<String> typingNotifiedChats = <String>[];

  @override
  Stream<RealtimeEvent> get events => _controller.stream;

  @override
  bool get isConnected => connected;

  @override
  Future<void> connect([String? accessTokenOverride]) async {
    connected = true;
  }

  @override
  Future<void> disconnect() async {
    connected = false;
  }

  @override
  void notifyTyping(String chatId) {
    typingNotifiedChats.add(chatId);
  }

  @override
  void stopTyping(String chatId) {}

  void emit(RealtimeEvent event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }

  @override
  void dispose() {
    unawaited(_controller.close());
    super.dispose();
  }
}
