import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/campus_map/data/api_map_remote_service.dart';

void main() {
  group('ApiMapRemoteService.resolveDownloadUrl', () {
    const baseUrl = 'https://api.trashly.me/api/v1';

    test('preserves /api/v1 prefix for leading-slash relative URLs', () {
      expect(
        ApiMapRemoteService.resolveDownloadUrl(
          baseUrl: baseUrl,
          rawDownloadUrl: '/campus/map/bundle?version=2',
          version: 2,
        ),
        'https://api.trashly.me/api/v1/campus/map/bundle?version=2',
      );
    });

    test('preserves /api/v1 prefix for bare relative URLs', () {
      expect(
        ApiMapRemoteService.resolveDownloadUrl(
          baseUrl: baseUrl,
          rawDownloadUrl: 'campus/map/bundle?version=2',
          version: 2,
        ),
        'https://api.trashly.me/api/v1/campus/map/bundle?version=2',
      );
    });

    test('does not double-prefix when relative URL already includes /api/v1',
        () {
      expect(
        ApiMapRemoteService.resolveDownloadUrl(
          baseUrl: baseUrl,
          rawDownloadUrl: '/api/v1/campus/map/bundle?version=2',
          version: 2,
        ),
        'https://api.trashly.me/api/v1/campus/map/bundle?version=2',
      );
    });

    test('handles trailing slash on baseUrl without producing double slashes',
        () {
      expect(
        ApiMapRemoteService.resolveDownloadUrl(
          baseUrl: 'https://api.trashly.me/api/v1/',
          rawDownloadUrl: '/campus/map/bundle',
          version: 3,
        ),
        'https://api.trashly.me/api/v1/campus/map/bundle',
      );
    });

    test('builds default bundle URL with version when download_url is empty',
        () {
      expect(
        ApiMapRemoteService.resolveDownloadUrl(
          baseUrl: baseUrl,
          rawDownloadUrl: '',
          version: 4,
        ),
        'https://api.trashly.me/api/v1/campus/map/bundle?version=4',
      );
    });

    test('returns absolute pre-signed URLs untouched', () {
      const signed =
          'https://r2.example.com/maps/campus_map_v1.zip?X-Amz-Signature=abc%2B123';
      expect(
        ApiMapRemoteService.resolveDownloadUrl(
          baseUrl: baseUrl,
          rawDownloadUrl: signed,
          version: 1,
        ),
        signed,
      );
    });
  });
}
