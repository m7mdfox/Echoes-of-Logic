import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../features/inventory/domain/inventory_stack.dart';
import '../../features/inventory/domain/item_definition.dart';
import '../../features/shop/application/shop_controller.dart';
import '../../features/shop/domain/shop_pricing.dart';
import '../theme/app_theme.dart';
import '../theme/game_ui.dart';
import '../theme/pixel_text.dart';

const String kShopHudAsset = 'assets/images/ui/shop_hud.png';
const String kShopBackgroundAsset = 'assets/images/ui/shop_background.png';
const String kShopkeeperAsset =
    'assets/images/characters/shopkeeper/shopkeepr.png';

/// Landscape shop for the Pathmere Trader.
///
/// The left side holds the shop background, the shopkeeper and the line the
/// keeper is saying. The right side holds the coin balance and the BUY, SELL,
/// TALK and EXIT entries. Presentation only: the overlay renders [state] and
/// reports intent; [ShopController] performs every coin and inventory change.
class ShopOverlay extends StatelessWidget {
  const ShopOverlay({
    super.key,
    required this.state,
    required this.coins,
    required this.stock,
    required this.stacks,
    required this.onView,
    required this.onBuy,
    required this.onSell,
    required this.onTalk,
    required this.onAdvanceTalk,
    required this.onClose,
  });

  final ShopState state;
  final int coins;
  final List<ItemDefinition> stock;
  final List<InventoryStack> stacks;
  final ValueChanged<ShopView> onView;
  final ValueChanged<ItemDefinition> onBuy;
  final ValueChanged<InventoryStack> onSell;
  final VoidCallback onTalk;
  final VoidCallback onAdvanceTalk;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return GameScrim(
      opacity: 0.9,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(960.0, constraints.maxWidth - 24);
            final height = math.min(560.0, constraints.maxHeight - 24);
            return Center(
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  key: const Key('shop-overlay'),
                  children: <Widget>[
                    Positioned.fill(
                      child: DecoratedBox(decoration: gamePanelDecoration()),
                    ),
                    Positioned.fill(
                      child: Image.asset(
                        kShopHudAsset,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.none,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Positioned.fill(
                      child: Padding(
                        // Keeps the content inside the frame's border and
                        // ornaments at every panel size.
                        padding: const EdgeInsets.fromLTRB(18, 44, 18, 20),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Expanded(flex: 2, child: _ShopStage(state: state)),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 1,
                              child: _ShopMenu(
                                state: state,
                                coins: coins,
                                stock: stock,
                                stacks: stacks,
                                onView: onView,
                                onBuy: onBuy,
                                onSell: onSell,
                                onTalk: onTalk,
                                onAdvanceTalk: onAdvanceTalk,
                                onClose: onClose,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Background, shopkeeper and speech box on the left of the shop.
class _ShopStage extends StatelessWidget {
  const _ShopStage({required this.state});

  static const String _greeting =
      'Welcome, traveller. Tonics, cells and potions, all fairly priced.';

  final ShopState state;

  @override
  Widget build(BuildContext context) {
    final line = state.view == ShopView.talk
        ? (state.currentTalkLine.isEmpty ? '...' : state.currentTalkLine)
        : (state.message ?? _greeting);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stageHeight = constraints.maxHeight;
        // Keep the sprite at an integer scale so the pixel art stays sharp,
        // while never letting it grow past the space left for it.
        final maxSpriteHeight = stageHeight * 0.58;
        const frameHeight = 109.0;
        final scale = (maxSpriteHeight / frameHeight).floor().clamp(1, 2);
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Positioned.fill(
                child: Opacity(
                  opacity: 0.85,
                  child: Image.asset(
                    kShopBackgroundAsset,
                    fit: BoxFit.contain,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.none,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: Center(child: _ShopkeeperSprite(scale: scale)),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      key: const Key('shop-dialogue'),
                      constraints: const BoxConstraints(minHeight: 52),
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      decoration: gamePanelDecoration(
                        borderColor: AppColors.ember.withValues(alpha: 0.6),
                        color: AppColors.voidBlack.withValues(alpha: 0.94),
                      ),
                      child: Text(
                        line,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: PixelText.of(
                          size: 8,
                          color: AppColors.parchment,
                          height: 1.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Four-frame shopkeeper strip, drawn at an integer scale with nearest sampling.
class _ShopkeeperSprite extends StatefulWidget {
  const _ShopkeeperSprite({this.scale = 2});

  final int scale;

  @override
  State<_ShopkeeperSprite> createState() => _ShopkeeperSpriteState();
}

class _ShopkeeperSpriteState extends State<_ShopkeeperSprite>
    with SingleTickerProviderStateMixin {
  static const int _frameCount = 4;
  static const double _frameWidth = 140;
  static const double _stripWidth = 555;
  static const double _frameHeight = 109;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = widget.scale;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final frame = (_controller.value * _frameCount).floor() % _frameCount;
        final alignmentX =
            (frame * _frameWidth) / (_stripWidth - _frameWidth) * 2 - 1;
        return ClipRect(
          child: SizedBox(
            width: _frameWidth * scale,
            height: _frameHeight * scale,
            child: Transform.scale(
              scale: scale.toDouble(),
              alignment: Alignment.topLeft,
              child: ClipRect(
                child: SizedBox(
                  width: _frameWidth,
                  height: _frameHeight,
                  child: Image.asset(
                    kShopkeeperAsset,
                    fit: BoxFit.none,
                    alignment: Alignment(alignmentX, 0),
                    filterQuality: FilterQuality.none,
                    isAntiAlias: false,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Coin balance and the shop's menu, lists and talk controls.
class _ShopMenu extends StatelessWidget {
  const _ShopMenu({
    required this.state,
    required this.coins,
    required this.stock,
    required this.stacks,
    required this.onView,
    required this.onBuy,
    required this.onSell,
    required this.onTalk,
    required this.onAdvanceTalk,
    required this.onClose,
  });

  final ShopState state;
  final int coins;
  final List<ItemDefinition> stock;
  final List<InventoryStack> stacks;
  final ValueChanged<ShopView> onView;
  final ValueChanged<ItemDefinition> onBuy;
  final ValueChanged<InventoryStack> onSell;
  final VoidCallback onTalk;
  final VoidCallback onAdvanceTalk;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text('COINS', style: PixelText.of(size: 9, color: AppColors.mist)),
            const Spacer(),
            Text(
              '$coins',
              key: const Key('shop-coins'),
              style: PixelText.of(size: 14, color: AppColors.ember),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(height: 2, color: AppColors.border),
        const SizedBox(height: 10),
        Expanded(child: _content()),
      ],
    );
  }

  Widget _content() {
    return switch (state.view) {
      ShopView.menu => _menu(),
      ShopView.buy => _buyList(),
      ShopView.sell => _sellList(),
      ShopView.talk => _talkPanel(),
    };
  }

  Widget _menu() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          GameMenuButton(
            key: const Key('shop-buy-tab'),
            label: 'BUY',
            onPressed: () => onView(ShopView.buy),
          ),
          const SizedBox(height: 6),
          GameMenuButton(
            key: const Key('shop-sell-tab'),
            label: 'SELL',
            onPressed: () => onView(ShopView.sell),
          ),
          const SizedBox(height: 6),
          GameMenuButton(
            key: const Key('shop-talk-tab'),
            label: 'TALK',
            onPressed: onTalk,
          ),
          const SizedBox(height: 6),
          GameMenuButton(
            key: const Key('shop-exit-button'),
            label: 'EXIT',
            leadingIcon: Icons.close,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }

  Widget _listHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: PixelText.of(
              size: 10,
              color: AppColors.ember,
              letterSpacing: 2,
            ),
          ),
          const Spacer(),
          TextButton(
            key: const Key('shop-back-button'),
            onPressed: () => onView(ShopView.menu),
            child: const Text('BACK'),
          ),
        ],
      ),
    );
  }

  Widget _buyList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _listHeader('BUY'),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.only(bottom: 4),
            itemCount: stock.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = stock[index];
              return _ShopRow(
                key: Key('shop-item-${item.id}'),
                name: item.name,
                detail: '${item.description} ${_effectLabel(item)}'.trim(),
                price: item.price,
                actionLabel: 'BUY',
                actionKey: Key('shop-buy-${item.id}'),
                enabled: coins >= item.price,
                onAction: () => onBuy(item),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _sellList() {
    final sellable = stacks
        .where((stack) => stack.item.price > 0)
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _listHeader('SELL'),
        Expanded(
          child: sellable.isEmpty
              ? Center(
                  child: Text(
                    'Nothing to sell.',
                    key: const Key('shop-sell-empty'),
                    style: PixelText.of(size: 8, color: AppColors.mist),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 4),
                  itemCount: sellable.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final stack = sellable[index];
                    return _ShopRow(
                      key: Key('shop-sell-row-${stack.item.id}'),
                      name: '${stack.item.name} x${stack.quantity}',
                      detail: stack.item.description,
                      price: sellPriceOf(stack.item),
                      actionLabel: 'SELL',
                      actionKey: Key('shop-sell-${stack.item.id}'),
                      enabled: true,
                      onAction: () => onSell(stack),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _talkPanel() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'TALK',
            style: PixelText.of(
              size: 10,
              color: AppColors.ember,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('shop-talk-next'),
            onPressed: onAdvanceTalk,
            child: Text(state.isLastTalkLine ? 'BACK' : 'NEXT'),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('shop-talk-menu'),
            onPressed: () => onView(ShopView.menu),
            child: const Text('MENU'),
          ),
        ],
      ),
    );
  }

  static String _effectLabel(ItemDefinition item) {
    if (item.healHp > 0) {
      return 'Restores ${item.healHp} HP.';
    }
    if (item.restoreStamina > 0) {
      return 'Restores ${item.restoreStamina} Stamina.';
    }
    return '';
  }
}

/// One item row: icon slot, name, description, price and action button.
class _ShopRow extends StatelessWidget {
  const _ShopRow({
    super.key,
    required this.name,
    required this.detail,
    required this.price,
    required this.actionLabel,
    required this.actionKey,
    required this.enabled,
    required this.onAction,
  });

  final String name;
  final String detail;
  final int price;
  final String actionLabel;
  final Key actionKey;
  final bool enabled;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: gamePanelDecoration(
        borderColor: AppColors.border.withValues(alpha: 0.7),
        color: AppColors.voidBlack.withValues(alpha: 0.55),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            _ItemSlot(label: name),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PixelText.of(
                            size: 9,
                            color: AppColors.parchment,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$price',
                        style: PixelText.of(size: 10, color: AppColors.ember),
                      ),
                    ],
                  ),
                  if (detail.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PixelText.of(
                        size: 7,
                        color: AppColors.mist,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              key: actionKey,
              onPressed: enabled ? onAction : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 32),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
              ),
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// Item icon slot. The project has no item icons yet, so the slot shows the
/// item's initial until the art is authored.
class _ItemSlot extends StatelessWidget {
  const _ItemSlot({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final initial = label.isEmpty ? '?' : label[0].toUpperCase();
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border, width: 1),
        color: AppColors.deepSlate.withValues(alpha: 0.8),
      ),
      child: Text(
        initial,
        style: PixelText.of(size: 12, color: AppColors.mist),
      ),
    );
  }
}
