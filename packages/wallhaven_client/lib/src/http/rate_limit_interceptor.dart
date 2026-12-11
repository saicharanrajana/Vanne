import 'dart:collection';

import 'package:dio/dio.dart';

/// Limits requests to [maxRequestsPerMinute] per sliding minute. When the
/// window is full, waits for the oldest request to leave it. [clock] and
/// [delay] are injectable so tests need not sleep.
final class RateLimitInterceptor extends Interceptor {
  /// Maximum requests allowed inside the sliding window.
  final int maxRequestsPerMinute;

  /// Returns the current instant. Injectable for deterministic tests.
  final DateTime Function() clock;

  /// Suspends execution for [duration]. Injectable for deterministic tests.
  final Future<void> Function(Duration duration) delay;

  /// Window length used by the limiter.
  static const Duration _windowDuration = Duration(minutes: 1);

  // Newest last; we only touch both ends, so a plain list suffices.
  final Queue<DateTime> _sentAtTimes = Queue<DateTime>();

  RateLimitInterceptor({
    required this.maxRequestsPerMinute,
    DateTime Function()? clock,
    Future<void> Function(Duration duration)? delay,
  }) : clock = clock ?? DateTime.now,
       delay = delay ?? ((duration) => Future<void>.delayed(duration));

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      while (_sentAtTimes.length >= maxRequestsPerMinute) {
        final oldest = _sentAtTimes.first;
        final elapsed = clock().difference(oldest);
        if (elapsed >= _windowDuration) {
          // Oldest entry has aged out of the window; drop it and re-check.
          _sentAtTimes.removeFirst();
          continue;
        }
        await delay(_windowDuration - elapsed);
      }
      final now = clock();
      // Purge aged-out entries so the queue does not grow unbounded.
      while (_sentAtTimes.isNotEmpty &&
          now.difference(_sentAtTimes.first) >= _windowDuration) {
        _sentAtTimes.removeFirst();
      }
      _sentAtTimes.addLast(now);
      handler.next(options);
    } catch (error, stackTrace) {
      // Not cancellation: the caller did not abort, so report an internal
      // (unknown) failure for error mapping.
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          error: 'Rate limiter failed: $error',
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
