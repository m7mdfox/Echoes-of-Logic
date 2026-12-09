import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/application/settings_controller.dart';
import '../theme/app_theme.dart';
import '../theme/game_ui.dart';
import '../theme/pixel_text.dart';

/// Settings card for dialogue legibility and controls.
///
/// It uses the shared panel and button chrome, and its body scrolls so the card
/// stays usable on a short landscape phone instead of clipping its last row.
class SettingsOverlay extends ConsumerStatefulWidget {
  const SettingsOverlay({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  ConsumerState<SettingsOverlay> createState() => _SettingsOverlayState();
}

enum _BindingTarget { interact, inventory, pause }

class _SettingsOverlayState extends ConsumerState<SettingsOverlay> {
  _BindingTarget? _capturing;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);

    return GameScrim(
      opacity: 0.8,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Focus(
              autofocus: true,
              onKeyEvent: (node, event) {
                final target = _capturing;
                if (target == null ||
                    event is! KeyDownEvent ||
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  return KeyEventResult.ignored;
                }
                final key = event.logicalKey;
                switch (target) {
                  case _BindingTarget.interact:
                    controller.setInteractKey(key);
                  case _BindingTarget.inventory:
                    controller.setInventoryKey(key);
                  case _BindingTarget.pause:
                    controller.setPauseKey(key);
                }
                setState(() => _capturing = null);
                return KeyEventResult.handled;
              },
              child: GamePanel(
                key: const Key('settings-overlay'),
                maxWidth: 620,
                maxHeight: 470,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const GamePanelHeader(title: 'SETTINGS'),
                    const SizedBox(height: 10),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _SectionLabel('DIALOGUE TEXT SIZE'),
                            const SizedBox(height: 8),
                            SegmentedButton<double>(
                              key: const Key('settings-font-scale'),
                              segments: const <ButtonSegment<double>>[
                                ButtonSegment<double>(
                                  value: 0.85,
                                  label: Text('S'),
                                ),
                                ButtonSegment<double>(
                                  value: 1.0,
                                  label: Text('M'),
                                ),
                                ButtonSegment<double>(
                                  value: 1.2,
                                  label: Text('L'),
                                ),
                                ButtonSegment<double>(
                                  value: 1.35,
                                  label: Text('XL'),
                                ),
                              ],
                              selected: <double>{settings.dialogueFontScale},
                              onSelectionChanged: (selection) => controller
                                  .setDialogueFontScale(selection.single),
                            ),
                            const SizedBox(height: 16),
                            _SectionLabel('CONTROLS'),
                            const SizedBox(height: 4),
                            _BindingRow(
                              key: const Key('settings-binding-interact'),
                              label: 'Interact',
                              keyLabel: settings.interactKey.keyLabel,
                              capturing: _capturing == _BindingTarget.interact,
                              onTap: () => setState(
                                () => _capturing = _BindingTarget.interact,
                              ),
                            ),
                            _BindingRow(
                              key: const Key('settings-binding-inventory'),
                              label: 'Inventory',
                              keyLabel: settings.inventoryKey.keyLabel,
                              capturing: _capturing == _BindingTarget.inventory,
                              onTap: () => setState(
                                () => _capturing = _BindingTarget.inventory,
                              ),
                            ),
                            _BindingRow(
                              key: const Key('settings-binding-pause'),
                              label: 'Pause',
                              keyLabel: settings.pauseKey.keyLabel,
                              capturing: _capturing == _BindingTarget.pause,
                              onTap: () => setState(
                                () => _capturing = _BindingTarget.pause,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        key: const Key('settings-close-button'),
                        onPressed: widget.onClose,
                        child: const Text('CLOSE'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: PixelText.of(size: 8, color: AppColors.mist, letterSpacing: 1.5),
    );
  }
}

class _BindingRow extends StatelessWidget {
  const _BindingRow({
    super.key,
    required this.label,
    required this.keyLabel,
    required this.capturing,
    required this.onTap,
  });

  final String label;
  final String keyLabel;
  final bool capturing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: PixelText.of(
                  size: 9,
                  color: AppColors.parchment,
                  letterSpacing: 1,
                ),
              ),
            ),
            Text(
              capturing ? 'PRESS A KEY…' : keyLabel,
              style: PixelText.of(
                size: 9,
                color: capturing ? AppColors.ember : AppColors.mist,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
