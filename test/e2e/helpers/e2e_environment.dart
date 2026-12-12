import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trashly/core/theme/app_typography.dart';

/// Configures deterministic offline test invariants for opaque-box E2E tests.
///
/// Ensures [TestWidgetsFlutterBinding] is initialized, disables runtime
/// `GoogleFonts` network fetching, disables [AppTypography.useGoogleFonts], and
/// installs an offline [HttpOverrides] that immediately returns HTTP 404 with
/// an empty stream so `Image.network` exercises `errorBuilder` fallbacks cleanly.
void ensureE2eEnvironment() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  AppTypography.useGoogleFonts = false;

  if (HttpOverrides.current is! _E2eOfflineHttpOverrides) {
    HttpOverrides.global = _E2eOfflineHttpOverrides();
  }
}

class _E2eOfflineHttpOverrides extends HttpOverrides {
  _E2eOfflineHttpOverrides();

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _OfflineHttpClient();
  }
}

class _OfflineHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _OfflineHttpClientRequest(method: method, uri: url);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _OfflineHttpClientRequest implements HttpClientRequest {
  _OfflineHttpClientRequest({
    required this.method,
    required this.uri,
  });

  @override
  final String method;

  @override
  final Uri uri;

  @override
  final HttpHeaders headers = _OfflineHttpHeaders();

  @override
  bool bufferOutput = true;

  @override
  int contentLength = -1;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  final Completer<HttpClientResponse> _doneCompleter =
      Completer<HttpClientResponse>();

  @override
  Future<HttpClientResponse> get done => _doneCompleter.future;

  @override
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {}

  @override
  Future<HttpClientResponse> close() async {
    const response = _OfflineHttpClientResponse();
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(response);
    }
    return response;
  }

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(const _OfflineHttpClientResponse());
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _OfflineHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  const _OfflineHttpClientResponse();

  @override
  int get statusCode => HttpStatus.notFound;

  @override
  String get reasonPhrase => 'Not Found';

  @override
  int get contentLength => 0;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get persistentConnection => false;

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  HttpHeaders get headers => _OfflineHttpHeaders();

  @override
  List<Cookie> get cookies => const <Cookie>[];

  @override
  X509Certificate? get certificate => null;

  @override
  HttpConnectionInfo? get connectionInfo => null;

  @override
  Future<HttpClientResponse> redirect([
    String? method,
    Uri? url,
    bool? followLoops,
  ]) async =>
      this;

  @override
  Future<Socket> detachSocket() =>
      Future<Socket>.error(const HttpException('Offline E2E test environment'));

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return const Stream<List<int>>.empty().listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
}

class _OfflineHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void remove(String name, Object value) {}

  @override
  void removeAll(String name) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  String? value(String name) => null;

  @override
  List<String>? operator [](String name) => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
