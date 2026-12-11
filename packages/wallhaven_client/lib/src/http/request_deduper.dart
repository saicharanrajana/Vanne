import 'dart:async';

import 'package:dio/dio.dart';

/// Shares one in-flight call between concurrent identical GETs. The shared
/// future is removed on completion (success or failure), so nothing is
/// cached. Trade-off: cancelling one waiter cancels all of them.
final class RequestDeduper {
  final Map<String, Future<Response<dynamic>>> _inFlightRequests = {};

  /// Returns an existing future for [key] or registers [startRequest] as the new
  /// in-flight request.
  Future<Response<dynamic>> run(
    String key,
    Future<Response<dynamic>> Function() startRequest,
  ) {
    final existingFuture = _inFlightRequests[key];
    if (existingFuture != null) return existingFuture;
    // Block body on purpose: an arrow would return the removed future, and
    // whenComplete would await the future it wraps (self-deadlock).
    final sharedFuture = startRequest().whenComplete(() {
      _inFlightRequests.remove(key);
    });
    _inFlightRequests[key] = sharedFuture;
    return sharedFuture;
  }
}
