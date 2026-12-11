import 'package:dio/dio.dart';

import 'api_key_manager.dart';

/// Adds the API key as the `X-API-Key` header. Header, not a URL
/// parameter, so the key never appears in URLs, cache keys or error URIs.
/// A header already pinned by the client is kept as-is.
final class ApiKeyInterceptor extends Interceptor {
  final ApiKeyManager _apiKeyManager;

  ApiKeyInterceptor(this._apiKeyManager);

  static const String headerName = 'X-API-Key';

  /// Marks requests whose credential was captured by the client at dispatch.
  static const String credentialCapturedExtra = 'wallhaven_credential_captured';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.extra[credentialCapturedExtra] == true ||
        options.headers.containsKey(headerName)) {
      handler.next(options);
      return;
    }
    final apiKey = _apiKeyManager.apiKey;
    if (apiKey != null && apiKey.isNotEmpty) {
      options.headers[headerName] = apiKey;
    }
    handler.next(options);
  }
}

/// Replaces [apiKey] in [text] with `<redacted>`, for safe logging.
String redactApiKey(String text, {String? apiKey}) {
  if (apiKey == null || apiKey.isEmpty) return text;
  return text.replaceAll(apiKey, '<redacted>');
}
