import 'package:intl/intl.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/services/image_cache_service.dart';
import '../../../shared/widgets/app_snack.dart';
import '../../../shared/widgets/app_toast.dart';

/// Image cache tile: shows accumulated disk cache size and clears on tap.
///
/// The size includes the active cache-manager directory and legacy
/// `extended_image` cache. Clearing removes disk and memory caches.
final class CacheTile extends StatefulWidget {
  const CacheTile({super.key});

  @override
  State<CacheTile> createState() => _CacheTileState();
}

final class _CacheTileState extends State<CacheTile> {
  int? _bytes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final bytes = await ImageCacheService.getCachedSizeBytes();
      if (!mounted) return;
      setState(() => _bytes = bytes);
    } catch (_) {
      if (!mounted) return;
      setState(() => _bytes = 0);
    }
  }

  String _format(int? bytes, String locale) {
    if (bytes == null) return 'Calculating…';
    if (bytes == 0) return '0 MB • Tap to clear';
    final mb = bytes / (1024 * 1024);
    if (mb < 0.1) {
      final kb = NumberFormat.decimalPatternDigits(
        locale: locale,
        decimalDigits: 1,
      ).format(bytes / 1024);
      return '$kb KB • Tap to clear';
    }
    final mbText = NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: 1,
    ).format(mb);
    return '$mbText MB • Tap to clear';
  }

  Future<void> _clear() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ok = await ImageCacheService.clearCache();
      await _refresh();
      if (!mounted) return;
      if (ok) {
        AppToast.show('Image cache cleared');
      } else {
        AppSnack.show(
          context,
          'Failed to clear cache',
          type: AppSnackType.error,
        );
      }
    } catch (error) {
      if (!mounted) return;
      AppSnack.show(
        context,
        'Failed to clear cache: $error',
        type: AppSnackType.error,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return M3EListItem(
      headline: 'Clear image cache',
      supportingText: _format(_bytes, locale),
      variant: M3ECardVariant.filled,
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: scheme.tertiaryContainer,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(
          PhosphorIconsFill.eraser,
          color: scheme.onTertiaryContainer,
          size: 20,
        ),
      ),
      trailing: _busy
          ? M3ELoadingIndicator(
              size: 24,
              color: scheme.primary,
              semanticLabel: 'Clearing cache',
            )
          : null,
      onTap: _busy ? null : _clear,
    );
  }
}
