import 'package:auto_route/auto_route.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../../../app/dependencies.dart';
import '../../../app/router/app_route.dart';
import '../../../app/theme/app_shapes.dart';
import '../../../shared/widgets/app_snack.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/bottom_padding.dart';
import '../application/settings_controller.dart';

/// Dedicated Wallhaven API key screen.
///
/// Explains why the key is optional and what it enables; stores it only in
/// platform secure storage. After saving, the full key is never displayed
/// again — only its presence.
final class ApiKeyScreen extends StatefulWidget {
  final VoidCallback onBack;

  const ApiKeyScreen({super.key, required this.onBack});

  @override
  State<ApiKeyScreen> createState() => _ApiKeyScreenState();
}

final class _ApiKeyScreenState extends State<ApiKeyScreen> {
  late final SettingsController settings = locator<SettingsController>();
  final _keyField = TextEditingController();
  final _keyFocus = FocusNode();
  bool _obscured = true;
  bool _saving = false;
  bool _removing = false;

  /// True while the user is entering a replacement for an existing key.
  bool _replacing = false;

  bool get _busy => _saving || _removing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !settings.hasApiKey.value) _keyFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    // Drop the plaintext from memory as soon as the screen leaves.
    _keyField.dispose();
    _keyFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final key = _keyField.text.trim();
    if (key.isEmpty) return;
    setState(() => _saving = true);
    try {
      await settings.saveApiKey(key);
      if (!mounted) return;
      _keyField.clear();
      _replacing = false;
      FocusManager.instance.primaryFocus?.unfocus();
      AppSnack.showRoot('API key saved securely.', type: AppSnackType.success);
    } catch (_) {
      if (mounted) {
        AppSnack.show(
          context,
          'Couldn’t save the API key.',
          type: AppSnackType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    if (_busy || !mounted) return;
    final confirmed = await context.router.root.push<bool>(
      const RemoveApiKeyDialogRoute(),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _removing = true);
    try {
      await settings.removeApiKey();
      // Signal-driven rebuild may have replaced this screen's subtree by the
      // time the future resolves — never touch `context` past this point.
      AppSnack.showRoot('API key removed.', type: AppSnackType.success);
      _keyField.clear();
      _replacing = false;
    } catch (_) {
      AppSnack.showRoot(
        'Couldn’t remove the API key.',
        type: AppSnackType.error,
      );
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  void _replace() {
    setState(() => _replacing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keyFocus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar(
            floating: true,
            snap: true,
            pinned: false,
            backgroundColor: theme.scaffoldBackgroundColor,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: AppBackButton(onPressed: widget.onBack),
            ),
            title: const Text('Wallhaven API key'),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                BottomPadding.of(context, minimum: 20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Text(
                    'Optional: add a key to enable NSFW results in Content '
                    'settings. It\u2019s stored securely, sent only to wallhaven.cc, '
                    'and never shown again after saving.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SignalBuilder(
                    builder: (context) {
                      final hasKey = settings.hasApiKey.value;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (hasKey && !_replacing)
                            const M3EListItem(
                              headline: 'A key is saved on this device.',
                              variant: M3ECardVariant.filled,
                              leading: Icon(PhosphorIconsBold.checkCircle),
                            )
                          else
                            TextField(
                              controller: _keyField,
                              focusNode: _keyFocus,
                              decoration: InputDecoration(
                                hintText: 'Paste your API key',
                                prefixIcon: const Icon(PhosphorIconsFill.key),
                                suffixIcon: IconButton(
                                  tooltip: _obscured ? 'Show key' : 'Hide key',
                                  onPressed: () =>
                                      setState(() => _obscured = !_obscured),
                                  icon: Icon(
                                    _obscured
                                        ? PhosphorIconsFill.eye
                                        : PhosphorIconsFill.eyeSlash,
                                  ),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppShapes.large,
                                  ),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppShapes.large,
                                  ),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppShapes.large,
                                  ),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.primary,
                                    width: 1,
                                  ),
                                ),
                              ),
                              obscureText: _obscured,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) {
                                if (_keyField.text.trim().isNotEmpty &&
                                    !_busy) {
                                  _save();
                                }
                              },
                              onChanged: (_) => setState(() {}),
                            ),
                          const SizedBox(height: 16),
                          if (hasKey && !_replacing) ...[
                            M3EButton.tonal(
                              size: M3EButtonSize.md,
                              onPressed: _busy ? null : _replace,
                              child: const Text('Replace key'),
                            ),
                            const SizedBox(height: 10),
                            M3EButton.icon(
                              style: M3EButtonStyle.outlined,
                              size: M3EButtonSize.md,
                              onPressed: _busy ? null : _remove,
                              icon: _removing
                                  ? const M3ELoadingIndicator(
                                      containerWidth: 24,
                                      containerHeight: 24,
                                      indicatorSize: 18,
                                      semanticLabel: 'Removing API key',
                                    )
                                  : const Icon(
                                      PhosphorIconsFill.trash,
                                      size: 16,
                                    ),
                              label: Text(
                                _removing ? 'Removing…' : 'Remove key',
                              ),
                            ),
                          ] else
                            M3EButton.icon(
                              style: M3EButtonStyle.filled,
                              size: M3EButtonSize.md,
                              onPressed: _keyField.text.trim().isEmpty || _busy
                                  ? null
                                  : _save,
                              icon: _saving
                                  ? M3ELoadingIndicator(
                                      containerWidth: 24,
                                      containerHeight: 24,
                                      indicatorSize: 18,
                                      color: theme.colorScheme.onPrimary,
                                      semanticLabel: 'Saving API key',
                                    )
                                  : const Icon(
                                      PhosphorIconsBold.check,
                                      size: 16,
                                    ),
                              label: Text(
                                _saving
                                    ? 'Saving…'
                                    : _replacing && hasKey
                                    ? 'Save new key'
                                    : 'Save key',
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
