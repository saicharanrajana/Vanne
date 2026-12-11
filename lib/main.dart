import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_startup.dart';
import 'app/dependencies.dart';
import 'shared/widgets/friendly_error_view.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();

  // Keep the native splash until the first screen (or error) is ready.
  FlutterNativeSplash.preserve(widgetsBinding: binding);

  // Larger image cache, so grid tiles are not evicted after viewing details.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 256 << 20;
  PaintingBinding.instance.imageCache.maximumSize = 4000;

  ErrorWidget.builder = (details) => FriendlyErrorView(details: details);

  // Debug only: mark oversized image decodes so they are easy to spot.
  if (kDebugMode) debugInvertOversizedImages = true;

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Paint the first frame now; bootstrap runs behind it in AppStartup.
  runApp(
    AppStartup(
      initialize: _initializeApp,
      onReady: FlutterNativeSplash.remove,
      child: const WallpaperApp(),
    ),
  );
}

/// App-wide initialization, off the first-frame path.
/// Safe to call again after a failure.
Future<void> _initializeApp() async {
  await initializeDateFormatting();
  await bootstrap();
}
