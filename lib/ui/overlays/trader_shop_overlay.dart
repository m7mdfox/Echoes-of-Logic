import 'package:flutter/material.dart';

import '../../features/inventory/domain/item_definition.dart';
import '../theme/app_theme.dart';

/// Twilight-slate shop front for the Pathmere Trader.
///
/// Presentation only: it shows the live coin balance and authored stock, and
/// disables a purchase the player cannot afford. The controller performs the
/// deduction and never lets coins go negative.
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
    final textTheme = Theme.of(context).textTheme;
    return ColoredBox(
      color: AppColors.voidBlack.withValues(alpha: 0.72),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620, maxHeight: 460),
            child: Material(
              key: const Key('trader-shop-overlay'),
              color: AppColors.deepSlate.withValues(alpha: 0.97),
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: AppColors.ember.withValues(alpha: 0.6)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'PATHMERE TRADER',
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.ember,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '$coins COINS',
                          key: const Key('shop-coins'),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.ember,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.builder(
                        itemCount: stock.length,
                        itemBuilder: (context, index) {
                          final item = stock[index];
                          final affordable = coins >= item.price;
                          return ListTile(
                            key: Key('shop-item-${item.id}'),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            title: Text(
                              item.name,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.parchment,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${item.description}\n${_effectLabel(item)}',
                              style: textTheme.bodySmall?.copyWith(
                                height: 1.35,
                              ),
                            ),
                            isThreeLine: true,
                            trailing: FilledButton(
                              key: Key('shop-buy-${item.id}'),
                              onPressed: affordable ? () => onBuy(item) : null,
                              child: Text('${item.price} ⛁ BUY'),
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
