import 'package:intl/intl.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/services/image_cache_service.dart';
import '../../../shared/widgets/app_snack.dart';
import '../../../shared/widgets/app_toast.dart';

/// Shows disk cache size; tap clears disk and memory caches.
final class CacheTile extends StatefulWidget {
  const CacheTile({super.key});

  @override
  State<CacheTile> createState() => _CacheTileState();
}

final class _CacheTileState extends State<CacheTile> {
  int? _cachedSizeBytes;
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
      setState(() => _cachedSizeBytes = bytes);
    } catch (_) {
      if (!mounted) return;
      setState(() => _cachedSizeBytes = 0);
    }
  }

  String _formatSize(int? bytes, String locale) {
    if (bytes == null) return 'Calculating…';
    if (bytes == 0) return '0 MB • Tap to clear';
    final sizeInMegabytes = bytes / (1024 * 1024);
    if (sizeInMegabytes < 0.1) {
      final kilobytesText = NumberFormat.decimalPatternDigits(
        locale: locale,
        decimalDigits: 1,
      ).format(bytes / 1024);
      return '$kilobytesText KB • Tap to clear';
    }
    final megabytesText = NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: 1,
    ).format(sizeInMegabytes);
    return '$megabytesText MB • Tap to clear';
  }

  Future<void> _clear() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final cleared = await ImageCacheService.clearCache();
      await _refresh();
      if (!mounted) return;
      if (cleared) {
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
      supportingText: _formatSize(_cachedSizeBytes, locale),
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
