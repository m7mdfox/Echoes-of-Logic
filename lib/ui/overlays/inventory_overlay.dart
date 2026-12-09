import 'package:flutter/material.dart';

import '../../features/inventory/application/inventory_controller.dart';
import '../../features/inventory/domain/inventory_stack.dart';
import '../../features/save/application/save_controller.dart';
import '../theme/app_theme.dart';
import '../theme/game_ui.dart';
import '../theme/pixel_text.dart';

/// Landscape-friendly inventory shell layered above the Flame game.
///
/// Presentation only: it renders [state] and reports selection, use and close
/// intent. It has no Flame imports, never touches engine components and never
/// applies an item effect itself. Its chrome is the shared [GamePanel], the
/// reference for the rest of the game's menus.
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
    return GameScrim(
      opacity: 0.78,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: GamePanel(
              key: const Key('inventory-overlay'),
              maxWidth: 760,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  GamePanelHeader(
                    title: 'INVENTORY',
                    trailing: '${state.coins} COINS',
                    trailingKey: const Key('inventory-coins'),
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
    );
  }
}

class _EmptyBag extends StatelessWidget {
  const _EmptyBag();

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('inventory-empty-state'),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(height: 20),
        Text(
          'YOUR BAG IS EMPTY',
          style: PixelText.of(size: 12, color: AppColors.parchment),
        ),
        const SizedBox(height: 10),
        Text(
          'Items you collect will appear here.',
          textAlign: TextAlign.center,
          style: PixelText.of(size: 8, color: AppColors.mist, height: 1.8),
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
      height: 210,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 280,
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
          const SizedBox(width: 12),
          Expanded(
            child: DecoratedBox(
              decoration: gamePanelDecoration(
                borderColor: AppColors.border.withValues(alpha: 0.7),
                color: AppColors.voidBlack.withValues(alpha: 0.6),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _SelectionDetails(stack: state.selected),
              ),
            ),
          ),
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
    final color = isSelected ? AppColors.ember : AppColors.mist;
    return Material(
      color: isSelected
          ? AppColors.ember.withValues(alpha: 0.16)
          : Colors.transparent,
      child: InkWell(
        key: Key('inventory-item-${stack.item.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: <Widget>[
              Text(
                isSelected ? '>' : ' ',
                style: PixelText.of(size: 9, color: AppColors.ember),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  stack.item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PixelText.of(size: 8, color: color, height: 1.4),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                stack.item.isKeyItem ? 'KEY' : 'x${stack.quantity}',
                style: PixelText.of(
                  size: 8,
                  color: stack.item.isKeyItem
                      ? AppColors.ember
                      : AppColors.mist,
                  height: 1.4,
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
    final stack = this.stack;

    if (stack == null) {
      return Align(
        alignment: Alignment.topLeft,
        child: Text(
          'Select an item to inspect it.',
          style: PixelText.of(size: 8, color: AppColors.mist, height: 1.8),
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
                  maxLines: 2,
                  style: PixelText.of(
                    size: 9,
                    color: AppColors.ember,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                stack.item.isKeyItem ? 'KEY ITEM' : 'x${stack.quantity}',
                style: PixelText.of(size: 8, color: AppColors.mist),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(height: 2, color: AppColors.border),
          const SizedBox(height: 10),
          Text(
            stack.item.description,
            style: PixelText.of(
              size: 8,
              color: AppColors.parchment,
              height: 1.9,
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
    final feedback = saveStatus.feedbackLabel;

    return Row(
      children: <Widget>[
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              feedback ?? '',
              key: const Key('inventory-save-status'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PixelText.of(
                size: 8,
                color: saveStatus.phase == SavePhase.failed
                    ? Theme.of(context).colorScheme.error
                    : AppColors.ember,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          key: const Key('inventory-save-button'),
          onPressed: saveStatus.isSaving ? null : onSave,
          child: Text(saveStatus.isSaving ? 'SAVING…' : 'SAVE'),
        ),
        const SizedBox(width: 10),
        FilledButton(
          key: const Key('inventory-use-button'),
          onPressed: state.canUseSelected ? onUse : null,
          child: const Text('USE'),
        ),
        const SizedBox(width: 10),
        FilledButton(
          key: const Key('inventory-close-button'),
          onPressed: onClose,
          child: const Text('CLOSE'),
        ),
      ],
    );
  }
}
