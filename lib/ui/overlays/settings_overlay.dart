import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/application/settings_controller.dart';
import '../theme/app_theme.dart';

/// Twilight-slate settings card for dialogue legibility and controls.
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
    final textTheme = Theme.of(context).textTheme;

    return ColoredBox(
      color: AppColors.voidBlack.withValues(alpha: 0.78),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620, maxHeight: 470),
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
              child: Material(
                key: const Key('settings-overlay'),
                color: AppColors.deepSlate.withValues(alpha: 0.97),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: AppColors.ember.withValues(alpha: 0.6),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'SETTINGS',
                        style: textTheme.titleMedium?.copyWith(
                          color: AppColors.ember,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'DIALOGUE TEXT SIZE',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.parchment,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<double>(
                        key: const Key('settings-font-scale'),
                        segments: const <ButtonSegment<double>>[
                          ButtonSegment<double>(value: 0.85, label: Text('S')),
                          ButtonSegment<double>(value: 1.0, label: Text('M')),
                          ButtonSegment<double>(value: 1.2, label: Text('L')),
                          ButtonSegment<double>(value: 1.35, label: Text('XL')),
                        ],
                        selected: <double>{settings.dialogueFontScale},
                        onSelectionChanged: (selection) =>
                            controller.setDialogueFontScale(selection.single),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'CONTROLS',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.parchment,
                        ),
                      ),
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
                        onTap: () =>
                            setState(() => _capturing = _BindingTarget.pause),
                      ),
                      const Spacer(),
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
      ),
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
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: Text(
        capturing ? 'PRESS A KEY…' : keyLabel,
        style: TextStyle(
          color: capturing ? AppColors.ember : AppColors.parchment,
          fontWeight: FontWeight.w600,
        ),
      ),
      onTap: onTap,
    );
  }
}
