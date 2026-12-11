import 'package:dio/dio.dart';

import '../auth/api_key_manager.dart';
import '../config/wallhaven_config.dart';
import '../auth/api_key_interceptor.dart';
import 'cache/cache_interceptor.dart';
import 'cache/cache_store.dart';
import 'rate_limit_interceptor.dart';

/// Builds the [Dio] for a [WallhavenClient]; the only place one is made.
/// Order matters: ApiKey → Cache → RateLimit → redacted logging. Cache
/// before rate limit, so hits cost no rate budget. Logging is last.
Dio buildDio(
  WallhavenConfig config, {
  required ApiKeyManager apiKeyManager,
  required CacheStore cacheStore,
  DateTime Function()? clock,
  Future<void> Function(Duration)? delay,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.baseUrl,
      connectTimeout: config.connectTimeout,
      receiveTimeout: config.receiveTimeout,
      sendTimeout: config.sendTimeout,
      responseType: ResponseType.json,
    ),
  );
  // Decode JSON in an isolate so parsing never blocks the UI.
  dio.transformer = FusedTransformer(contentLengthIsolateThreshold: 0);
  dio.interceptors.addAll([
    ApiKeyInterceptor(apiKeyManager),
    CacheInterceptor(
      store: cacheStore,
      config: config,
      clock: clock,
      authScope: () => apiKeyManager.authScope,
    ),
    RateLimitInterceptor(
      maxRequestsPerMinute: config.requestsPerMinute,
      clock: clock,
      delay: delay,
    ),
    if (config.enableLogging) createRedactingLogInterceptor(apiKeyManager),
  ]);
  return dio;
}

/// Logging with no request headers, so the API key is never logged
/// (even a key pinned before a rotation).
Interceptor createRedactingLogInterceptor(
  ApiKeyManager apiKeyManager, {
  void Function(String line)? logPrint,
}) {
  void printLine(Object line) => (logPrint ?? defaultPrint)(
    redactApiKey('$line', apiKey: apiKeyManager.apiKey),
  );
  return LogInterceptor(
    requestHeader: false,
    requestBody: true,
    responseBody: false,
    error: true,
    logPrint: printLine,
  );
}

void defaultPrint(String line) {
  // ignore: avoid_print
  print(line);
}
