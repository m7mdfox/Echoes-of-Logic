import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'pixel_text.dart';

/// Full-screen dim behind a menu surface.
///
/// Every overlay uses the same scrim so the game world behind it reads as
/// context rather than competition with the panel.
class GameScrim extends StatelessWidget {
  const GameScrim({super.key, this.opacity = 0.78, this.child});

  final double opacity;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.voidBlack.withValues(alpha: opacity),
      child: child,
    );
  }
}

/// Centred dark panel with the game's shared chrome.
///
/// Presentation only: it draws a surface and pads its child, and never owns
/// state.
class GamePanel extends StatelessWidget {
  const GamePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 16),
    this.borderColor,
    this.maxWidth,
    this.maxHeight,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? borderColor;
  final double? maxWidth;
  final double? maxHeight;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: maxWidth ?? double.infinity,
        maxHeight: maxHeight ?? double.infinity,
      ),
      child: DecoratedBox(
        decoration: gamePanelDecoration(borderColor: borderColor),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Title line used at the top of every panel.
///
/// The gold title on the left and the quiet trailing line on the right give the
/// same hierarchy to inventory, shop, settings and dialogue screens.
class GamePanelHeader extends StatelessWidget {
  const GamePanelHeader({
    super.key,
    required this.title,
    this.trailing,
    this.trailingKey,
    this.titleKey,
  });

  final String title;
  final String? trailing;
  final Key? trailingKey;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            key: titleKey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PixelText.of(
              size: 13,
              color: AppColors.ember,
              letterSpacing: 2.5,
            ),
          ),
        ),
        if (trailing != null && trailing.isNotEmpty)
          Text(
            trailing,
            key: trailingKey,
            maxLines: 1,
            style: PixelText.of(size: 9, color: AppColors.mist),
          ),
      ],
    );
  }
}

/// Wide menu entry for title, pause and choice menus.
///
/// It is a [FilledButton] so it keeps the shared button theme, focus handling
/// and disabled state; the leading arrow marks the entry as the game-like
/// selection affordance used across the menus.
class GameMenuButton extends StatelessWidget {
  const GameMenuButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon = Icons.chevron_right,
    this.trailingLabel,
    this.selected = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final String? trailingLabel;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = onPressed == null
        ? AppColors.mist.withValues(alpha: 0.6)
        : (selected ? AppColors.ember : AppColors.parchment);
    final trailing = trailingLabel;
    return FilledButton(
      onPressed: onPressed,
      style: selected
          ? FilledButton.styleFrom(
              backgroundColor: AppColors.ember.withValues(alpha: 0.18),
            )
          : null,
      child: Row(
        children: <Widget>[
          if (leadingIcon != null) ...<Widget>[
            Icon(leadingIcon, size: 16, color: color),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PixelText.of(
                size: 12,
                color: color,
                letterSpacing: 2,
                height: 1.2,
              ),
            ),
          ),
          if (trailing != null && trailing.isNotEmpty)
            Text(
              trailing,
              style: PixelText.of(
                size: 10,
                color: AppColors.mist,
                letterSpacing: 1.4,
                height: 1.2,
              ),
            ),
        ],
      ),
    );
  }
}

/// Small right-aligned status line, for save feedback and hints.
class GameStatusLine extends StatelessWidget {
  const GameStatusLine({super.key, required this.text, this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.right,
      style: PixelText.of(
        size: 9,
        color: isError ? Theme.of(context).colorScheme.error : AppColors.ember,
      ),
    );
  }
}
