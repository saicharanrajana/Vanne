import 'package:auto_route/auto_route.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../../../app/dependencies.dart';
import '../../../app/router/app_route.dart';
import '../../../app/theme/app_shapes.dart';
import '../../../shared/widgets/app_snack.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/bottom_padding.dart';
import '../application/settings_controller.dart';

/// Wallhaven API key screen. Key goes to secure storage only and is
/// never shown again after saving, only its presence.
final class ApiKeyScreen extends StatefulWidget {
  final VoidCallback onBack;

  const ApiKeyScreen({super.key, required this.onBack});

  @override
  State<ApiKeyScreen> createState() => _ApiKeyScreenState();
}

final class _ApiKeyScreenState extends State<ApiKeyScreen> {
  late final SettingsController settings = locator<SettingsController>();
  final _keyController = TextEditingController();
  final _keyFocusNode = FocusNode();
  bool _keyObscured = true;
  bool _saving = false;
  bool _removing = false;

  /// True while entering a replacement key.
  bool _enteringReplacementKey = false;

  bool get _busy => _saving || _removing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !settings.hasApiKey.value) _keyFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    // Drop plaintext key on leaving.
    _keyController.dispose();
    _keyFocusNode.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final key = _keyController.text.trim();
    if (key.isEmpty) return;
    setState(() => _saving = true);
    try {
      await settings.saveApiKey(key);
      if (!mounted) return;
      _keyController.clear();
      _enteringReplacementKey = false;
      FocusManager.instance.primaryFocus?.unfocus();
      AppToast.show('API key saved securely.');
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
      // Rebuild may have replaced this subtree; do not touch context now.
      AppToast.show('API key removed.');
      _keyController.clear();
      _enteringReplacementKey = false;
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
    setState(() => _enteringReplacementKey = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keyFocusNode.requestFocus();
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
            toolbarHeight: 56,
            leadingWidth: AppBackButton.leadingWidth,
            titleSpacing: AppBackButton.titleSpacing,
            centerTitle: false,
            leading: LeadingBackButton(onPressed: widget.onBack),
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
                          if (hasKey && !_enteringReplacementKey)
                            const M3EListItem(
                              headline: 'A key is saved on this device.',
                              variant: M3ECardVariant.filled,
                              leading: Icon(PhosphorIconsBold.checkCircle),
                            )
                          else
                            TextField(
                              controller: _keyController,
                              focusNode: _keyFocusNode,
                              decoration: InputDecoration(
                                hintText: 'Paste your API key',
                                prefixIcon: const Icon(PhosphorIconsFill.key),
                                suffixIcon: IconButton(
                                  tooltip: _keyObscured
                                      ? 'Show key'
                                      : 'Hide key',
                                  onPressed: () => setState(
                                    () => _keyObscured = !_keyObscured,
                                  ),
                                  icon: Icon(
                                    _keyObscured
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
                              obscureText: _keyObscured,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) {
                                if (_keyController.text.trim().isNotEmpty &&
                                    !_busy) {
                                  _save();
                                }
                              },
                              onChanged: (_) => setState(() {}),
                            ),
                          const SizedBox(height: 16),
                          if (hasKey && !_enteringReplacementKey) ...[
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
                              onPressed:
                                  _keyController.text.trim().isEmpty || _busy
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
                                    : _enteringReplacementKey && hasKey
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
