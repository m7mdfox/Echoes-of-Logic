import 'package:flutter/material.dart';

import '../../features/dialogue/domain/dialogue_emotion.dart';
import '../portraits/portrait_catalog.dart';

/// Dialogue portrait for the speaking character.
///
/// Presentation only: it looks up the existing sprite for [speaker] and
/// [emotion], and shows nothing when the speaker has no portrait. The sprite is
/// painted at its native pixel size with nearest-neighbour sampling, so it is
/// never stretched, blurred or redrawn.
class DialoguePortrait extends StatelessWidget {
  const DialoguePortrait({
    super.key,
    required this.speaker,
    required this.emotion,
  });

  /// Display size of the sprite: its native size times the character's
  /// whole-number scale, so the art is never stretched unevenly.
  static Size sizeFor(String speaker) {
    final native = DialoguePortraitCatalog.nativeSizeFor(speaker);
    if (native == null) {
      return const Size(98, 98);
    }
    final scale = DialoguePortraitCatalog.displayScaleFor(speaker);
    return Size(native.width * scale, native.height * scale);
  }

  final String speaker;
  final DialogueEmotion emotion;

  @override
  Widget build(BuildContext context) {
    final asset = DialoguePortraitCatalog.assetFor(speaker, emotion);
    if (asset == null) {
      return const SizedBox.shrink();
    }
    return SizedBox.fromSize(
      key: const Key('dialogue-portrait'),
      size: sizeFor(speaker),
      child: Image.asset(
        asset,
        key: const Key('dialogue-portrait-image'),
        // Whole-number scale with nearest-neighbour sampling: the source
        // pixels stay square and sharp.
        width: sizeFor(speaker).width,
        height: sizeFor(speaker).height,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.none,
        isAntiAlias: false,
        excludeFromSemantics: true,
        semanticLabel: '$speaker portrait',
      ),
    );
  }
}
