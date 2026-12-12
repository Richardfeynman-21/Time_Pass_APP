import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Executes [action] while capturing all [FlutterError.onError] reports and
/// `tester.takeException()` exceptions, failing immediately with viewport
/// diagnostics if any layout overflow or uncaught framework error occurs.
Future<T> guardFlutterErrors<T>(
  WidgetTester tester,
  Future<T> Function() action,
) async {
  final FlutterExceptionHandler? previousOnError = FlutterError.onError;
  final List<FlutterErrorDetails> capturedErrors = <FlutterErrorDetails>[];

  FlutterError.onError = (FlutterErrorDetails details) {
    capturedErrors.add(details);
  };

  Object? actionFailure;
  StackTrace? actionStack;
  T? result;

  try {
    result = await action();
  } catch (error, stackTrace) {
    actionFailure = error;
    actionStack = stackTrace;
  } finally {
    FlutterError.onError = previousOnError;
  }

  final Object? pendingException = tester.takeException();

  if (capturedErrors.isNotEmpty || pendingException != null) {
    final dpr = tester.view.devicePixelRatio;
    final logicalSize = tester.view.physicalSize / (dpr == 0 ? 1.0 : dpr);
    final buffer = StringBuffer()
      ..writeln(
        'guardFlutterErrors caught exception(s) at viewport '
        '${logicalSize.width.toStringAsFixed(0)}x'
        '${logicalSize.height.toStringAsFixed(0)} '
        '(physicalSize=${tester.view.physicalSize}, dpr=$dpr):',
      );

    for (var i = 0; i < capturedErrors.length; i++) {
      final details = capturedErrors[i];
      final summary = details.exceptionAsString();
      final isOverflow = summary.contains('RenderFlex overflowed');
      buffer.writeln(
        '  [${i + 1}]${isOverflow ? ' [RENDERFLEX OVERFLOW]' : ''} $summary',
      );
      if (details.context != null) {
        buffer.writeln('      context: ${details.context}');
      }
      if (details.stack != null) {
        buffer.writeln('      ${details.stack.toString().split('\n').take(6).join('\n      ')}');
      }
    }

    if (pendingException != null) {
      final summary = pendingException.toString();
      final isOverflow = summary.contains('RenderFlex overflowed');
      buffer.writeln(
        '  [takeException]${isOverflow ? ' [RENDERFLEX OVERFLOW]' : ''} $summary',
      );
    }

    if (actionFailure != null) {
      buffer.writeln('  [actionFailure] $actionFailure');
    }

    fail(buffer.toString());
  }

  if (actionFailure != null) {
    Error.throwWithStackTrace(actionFailure, actionStack!);
  }

  return result as T;
}
