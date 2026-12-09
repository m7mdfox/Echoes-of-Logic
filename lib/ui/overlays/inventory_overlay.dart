import 'package:flutter/material.dart';

import '../../features/inventory/application/inventory_controller.dart';
import '../../features/inventory/domain/inventory_stack.dart';
import '../../features/save/application/save_controller.dart';
import '../theme/app_theme.dart';

/// Landscape-friendly inventory shell layered above the Flame game.
///
/// Presentation only: it renders [state] and reports selection, use and close
/// intent. It has no Flame imports, never touches engine components and never
/// applies an item effect itself.
class InventoryOverlay extends StatelessWidget {
  const InventoryOverlay({
    super.key,
    required this.state,
    required this.onSelect,
    required this.onUse,
    required this.onClose,
    required this.onSave,
    this.saveStatus = const SaveStatus(),
  });

  final InventoryState state;
  final ValueChanged<String?> onSelect;
  final VoidCallback onUse;
  final VoidCallback onClose;
  final VoidCallback onSave;
  final SaveStatus saveStatus;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.voidBlack.withValues(alpha: 0.72),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Material(
                key: const Key('inventory-overlay'),
                color: AppColors.deepSlate.withValues(alpha: 0.96),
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
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'INVENTORY',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: AppColors.ember,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          Text(
                            '${state.coins} COINS',
                            key: const Key('inventory-coins'),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.ember),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (state.isEmpty)
                        const _EmptyBag()
                      else
                        _ItemArea(state: state, onSelect: onSelect),
                      const SizedBox(height: 12),
                      _Actions(
                        state: state,
                        onUse: onUse,
                        onClose: onClose,
                        onSave: onSave,
                        saveStatus: saveStatus,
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

class _EmptyBag extends StatelessWidget {
  const _EmptyBag();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      key: const Key('inventory-empty-state'),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(height: 20),
        Text(
          'YOUR BAG IS EMPTY',
          style: textTheme.titleMedium?.copyWith(color: AppColors.parchment),
        ),
        const SizedBox(height: 8),
        Text(
          'Items you collect will appear here.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _ItemArea extends StatelessWidget {
  const _ItemArea({required this.state, required this.onSelect});

  final InventoryState state;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 260,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 220,
            child: ListView.builder(
              itemCount: state.stacks.length,
              itemBuilder: (context, index) {
                final stack = state.stacks[index];
                return _ItemTile(
                  stack: stack,
                  isSelected: stack.item.id == state.selectedItemId,
                  onTap: () => onSelect(stack.item.id),
                );
              },
            ),
          ),
          const SizedBox(width: 16),
          Expanded(child: _SelectionDetails(stack: state.selected)),
        ],
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.stack,
    required this.isSelected,
    required this.onTap,
  });

  final InventoryStack stack;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: isSelected
          ? AppColors.ember.withValues(alpha: 0.14)
          : Colors.transparent,
      child: InkWell(
        key: Key('inventory-item-${stack.item.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  stack.item.name,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: isSelected ? AppColors.parchment : AppColors.mist,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                stack.item.isKeyItem ? 'KEY' : 'x${stack.quantity}',
                style: textTheme.bodySmall?.copyWith(
                  color: stack.item.isKeyItem ? AppColors.ember : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectionDetails extends StatelessWidget {
  const _SelectionDetails({required this.stack});

  final InventoryStack? stack;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stack = this.stack;

    if (stack == null) {
      return Align(
        alignment: Alignment.topLeft,
        child: Text(
          'Select an item to inspect it.',
          style: textTheme.bodySmall,
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  stack.item.name,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.ember,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                stack.item.isKeyItem ? 'KEY ITEM' : 'x${stack.quantity}',
                style: textTheme.bodySmall?.copyWith(
                  color: stack.item.isKeyItem ? AppColors.ember : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            stack.item.description,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.parchment,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.state,
    required this.onUse,
    required this.onClose,
    required this.onSave,
    required this.saveStatus,
  });

  final InventoryState state;
  final VoidCallback onUse;
  final VoidCallback onClose;
  final VoidCallback onSave;
  final SaveStatus saveStatus;

  @override
  Widget build(BuildContext context) {
    final buttonPadding = const EdgeInsets.symmetric(
      horizontal: 20,
      vertical: 12,
    );
    final feedback = saveStatus.feedbackLabel;
    final theme = Theme.of(context);

    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            feedback ?? '',
            key: const Key('inventory-save-status'),
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: saveStatus.phase == SavePhase.failed
                  ? theme.colorScheme.error
                  : AppColors.ember,
            ),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          key: const Key('inventory-save-button'),
          onPressed: saveStatus.isSaving ? null : onSave,
          style: FilledButton.styleFrom(padding: buttonPadding),
          child: Text(saveStatus.isSaving ? 'SAVING…' : 'SAVE'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          key: const Key('inventory-use-button'),
          onPressed: state.canUseSelected ? onUse : null,
          style: FilledButton.styleFrom(padding: buttonPadding),
          child: const Text('USE'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          key: const Key('inventory-close-button'),
          onPressed: onClose,
          style: FilledButton.styleFrom(padding: buttonPadding),
          child: const Text('CLOSE'),
        ),
      ],
    );
  }
}
