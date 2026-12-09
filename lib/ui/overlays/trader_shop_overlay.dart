import 'package:flutter/material.dart';

import '../../features/inventory/domain/item_definition.dart';
import '../theme/app_theme.dart';
import '../theme/game_ui.dart';
import '../theme/pixel_text.dart';

/// Twilight-slate shop front for the Pathmere Trader.
///
/// Presentation only: it shows the live coin balance and authored stock, and
/// disables a purchase the player cannot afford. The controller performs the
/// deduction and never lets coins go negative. The panel, header and buttons
/// come from the shared UI kit so the shop matches every other screen.
class TraderShopOverlay extends StatelessWidget {
  const TraderShopOverlay({
    super.key,
    required this.coins,
    required this.stock,
    required this.onBuy,
    required this.onClose,
  });

  final int coins;
  final List<ItemDefinition> stock;
  final ValueChanged<ItemDefinition> onBuy;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return GameScrim(
      opacity: 0.78,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: GamePanel(
              key: const Key('trader-shop-overlay'),
              maxWidth: 680,
              maxHeight: 460,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  GamePanelHeader(
                    title: 'PATHMERE TRADER',
                    trailing: '$coins COINS',
                    trailingKey: const Key('shop-coins'),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      itemCount: stock.length,
                      itemBuilder: (context, index) {
                        final item = stock[index];
                        final affordable = coins >= item.price;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: DecoratedBox(
                            key: Key('shop-item-${item.id}'),
                            decoration: gamePanelDecoration(
                              borderColor: AppColors.border.withValues(
                                alpha: 0.7,
                              ),
                              color: AppColors.voidBlack.withValues(alpha: 0.5),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                10,
                                10,
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          item.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: PixelText.of(
                                            size: 9,
                                            color: AppColors.parchment,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '${item.description} '
                                          '${_effectLabel(item)}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: PixelText.of(
                                            size: 8,
                                            color: AppColors.mist,
                                            height: 1.7,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  FilledButton(
                                    key: Key('shop-buy-${item.id}'),
                                    onPressed: affordable
                                        ? () => onBuy(item)
                                        : null,
                                    child: Text('${item.price} BUY'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      key: const Key('shop-close-button'),
                      onPressed: onClose,
                      child: const Text('LEAVE'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _effectLabel(ItemDefinition item) {
    if (item.healHp > 0) {
      return 'Restores ${item.healHp} HP';
    }
    if (item.restoreStamina > 0) {
      return 'Restores ${item.restoreStamina} Stamina';
    }
    return 'Key item';
  }
}
