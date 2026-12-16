import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_post_media_preview.dart';

Future<Uint8List> _createPngBytes(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFFE5232F),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return byteData!.buffer.asUint8List();
}

class _FakeImageHttpClient implements HttpClient {
  _FakeImageHttpClient(this._responses);

  final Map<String, Uint8List> _responses;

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
    return _FakeImageRequest(_responses[url.toString()]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeImageRequest implements HttpClientRequest {
  _FakeImageRequest(this._bytes);

  final Uint8List? _bytes;
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();
  final Completer<HttpClientResponse> _done = Completer<HttpClientResponse>();

  @override
  HttpHeaders get headers => _headers;

  @override
  Future<HttpClientResponse> get done => _done.future;

  @override
  Future<HttpClientResponse> close() async {
    final response = _FakeImageResponse(_bytes);
    if (!_done.isCompleted) {
      _done.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeImageResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeImageResponse(this._bytes);

  final Uint8List? _bytes;
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();

  @override
  int get statusCode => _bytes != null ? HttpStatus.ok : HttpStatus.notFound;

  @override
  int get contentLength => _bytes?.length ?? 0;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  HttpHeaders get headers => _headers;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => _bytes != null ? 'OK' : 'Not Found';

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final stream = _bytes == null
        ? const Stream<List<int>>.empty()
        : Stream<List<int>>.value(_bytes);
    return stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  testWidgets(
    'TrashlyPostMediaPreview preserves natural aspect ratios without cacheHeight distortion',
    (tester) async {
      late Uint8List portraitPng;
      late Uint8List squarePng;
      late Uint8List landscapePng;
      await tester.runAsync(() async {
        portraitPng = await _createPngBytes(300, 400);
        squarePng = await _createPngBytes(300, 300);
        landscapePng = await _createPngBytes(400, 200);
      });

      final urls = <String, Uint8List>{
        'https://cdn.trashly.me/portrait.png': portraitPng,
        'https://cdn.trashly.me/square.png': squarePng,
        'https://cdn.trashly.me/landscape.png': landscapePng,
      };

      await HttpOverrides.runZoned(
        () async {
          Future<Size> pumpUrl(String url) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: TrashlyTheme.light,
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: 300,
                      child: TrashlyPostMediaPreview(
                        key: ValueKey<String>(url),
                        imageUrls: <String>[url],
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.runAsync(() async {
              await Future<void>.delayed(const Duration(milliseconds: 50));
            });
            await tester.pumpAndSettle();

            final imgWidget = tester.widget<Image>(find.byType(Image));
            final resizeProvider = imgWidget.image as ResizeImage;
            expect(resizeProvider.width, isNotNull);
            // Must never constrain both width & height simultaneously, or Skia squishes/stretches!
            expect(resizeProvider.height, isNull);

            return tester.getSize(find.byType(Image));
          }

          final portraitSize =
              await pumpUrl('https://cdn.trashly.me/portrait.png');
          expect(portraitSize.width, closeTo(300, 1));
          expect(portraitSize.height, closeTo(400, 1));

          final squareSize =
              await pumpUrl('https://cdn.trashly.me/square.png');
          expect(squareSize.width, closeTo(300, 1));
          expect(squareSize.height, closeTo(300, 1));

          final landscapeSize =
              await pumpUrl('https://cdn.trashly.me/landscape.png');
          expect(landscapeSize.width, closeTo(300, 1));
          expect(landscapeSize.height, closeTo(150, 1));

          // Multi-image grid never forces cacheHeight either.
          await tester.pumpWidget(
            MaterialApp(
              theme: TrashlyTheme.dark,
              home: const Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 300,
                    child: TrashlyPostMediaPreview(
                      imageUrls: <String>[
                        'https://cdn.trashly.me/portrait.png',
                        'https://cdn.trashly.me/landscape.png',
                        'https://cdn.trashly.me/square.png',
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          });
          await tester.pumpAndSettle();

          final gridImages = tester.widgetList<Image>(find.byType(Image));
          expect(gridImages.length, 3);
          for (final img in gridImages) {
            final provider = img.image as ResizeImage;
            expect(provider.width, 720);
            expect(provider.height, isNull);
          }
          expect(tester.takeException(), isNull);
        },
        createHttpClient: (_) => _FakeImageHttpClient(urls),
      );
    },
  );
}
