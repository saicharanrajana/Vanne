import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens URLs in an in-app browser, so screens/tests need not touch the plugin.
final class UrlLauncherService {
  final Future<bool> Function(Uri) _launchHandler;

  UrlLauncherService({Future<bool> Function(Uri)? launch})
    : _launchHandler = launch ?? _launchUrl;

  static Future<bool> _launchUrl(Uri url) {
    return launchUrl(
      url,
      mode: LaunchMode.inAppBrowserView,
      browserConfiguration: const BrowserConfiguration(showTitle: true),
      webViewConfiguration: const WebViewConfiguration(
        enableJavaScript: true,
        enableDomStorage: true,
      ),
    );
  }

  /// Launches [url] in-app; false when no handler is available.
  Future<bool> openInApp(Uri url) async {
    try {
      return await _launchHandler(url);
    } on PlatformException {
      return false;
    }
  }
}
