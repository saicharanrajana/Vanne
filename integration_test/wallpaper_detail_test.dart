import 'package:integration_test/integration_test.dart';

import '../test/journeys/wallpaper_detail_test.dart' as journeys;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  journeys.registerWallpaperDetailJourneys(transitionOnly: true);
}
