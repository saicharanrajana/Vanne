import 'package:wallhaven_client/wallhaven_client.dart';

/// Nearest Wallhaven search color for a hex string (any case, `#` optional).
// Wallhaven accepts only 29 discrete colors, so an exact palette color
// must map to the nearest one instead of filtering nothing.
WallhavenColor? wallhavenColorForHex(String hex) {
  var hexText = hex.trim().replaceFirst('#', '').toLowerCase();
  if (hexText.length == 3) {
    hexText = hexText.split('').map((digit) => '$digit$digit').join();
  }
  if (hexText.length != 6) return null;
  final red = int.tryParse(hexText.substring(0, 2), radix: 16);
  final green = int.tryParse(hexText.substring(2, 4), radix: 16);
  final blue = int.tryParse(hexText.substring(4, 6), radix: 16);
  if (red == null || green == null || blue == null) return null;
  // Exact match first.
  for (final color in WallhavenColor.values) {
    if (color.hex.toLowerCase() == hexText) return color;
  }
  WallhavenColor? bestColor;
  var bestDistance = double.infinity;
  for (final color in WallhavenColor.values) {
    final candidateRed = int.parse(color.hex.substring(0, 2), radix: 16);
    final candidateGreen = int.parse(color.hex.substring(2, 4), radix: 16);
    final candidateBlue = int.parse(color.hex.substring(4, 6), radix: 16);
    final redDelta = (red - candidateRed).toDouble();
    final greenDelta = (green - candidateGreen).toDouble();
    final blueDelta = (blue - candidateBlue).toDouble();
    final distance =
        redDelta * redDelta + greenDelta * greenDelta + blueDelta * blueDelta;
    if (distance < bestDistance) {
      bestDistance = distance;
      bestColor = color;
    }
  }
  return bestColor;
}
