/// Typed exception parsed from the backend `{ "error": { "code", "message", "field" } }` envelope.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.field,
  });

  final int? statusCode;
  final String code;
  final String message;
  final String? field;

  bool get isDoxxBlocked => code == 'DOXX_BLOCKED';
  bool get isHandleTaken => code == 'HANDLE_TAKEN';
  bool get isRateLimited => code == 'RATE_LIMITED' || statusCode == 429;
  bool get isValidationError => code == 'VALIDATION_ERROR';
  bool get isUnauthorized => code == 'UNAUTHORIZED' || statusCode == 401;
  bool get isNotFound => code == 'NOT_FOUND' || statusCode == 404;

  factory ApiException.fromResponseBody({
    required int? statusCode,
    required dynamic data,
    String fallbackMessage = 'Request failed. Please try again.',
  }) {
    if (data is Map<String, dynamic>) {
      final error = data['error'];
      if (error is Map<String, dynamic>) {
        return ApiException(
          statusCode: statusCode,
          code: (error['code'] as String?) ?? _defaultCode(statusCode),
          message: (error['message'] as String?) ?? fallbackMessage,
          field: error['field'] as String?,
        );
      }
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) {
        return ApiException(
          statusCode: statusCode,
          code: _defaultCode(statusCode),
          message: detail,
        );
      }
    }
    return ApiException(
      statusCode: statusCode,
      code: _defaultCode(statusCode),
      message: fallbackMessage,
    );
  }

  static String _defaultCode(int? statusCode) {
    return switch (statusCode) {
      401 => 'UNAUTHORIZED',
      404 => 'NOT_FOUND',
      422 => 'VALIDATION_ERROR',
      429 => 'RATE_LIMITED',
      _ => 'API_ERROR',
    };
  }

  @override
  String toString() => 'ApiException($code, status=$statusCode): $message';
}
