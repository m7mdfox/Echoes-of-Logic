import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import '../../core/constants/app_assets.dart';
import 'battle_sequence_frames.dart';

/// Loads the battle stage's authored PNG sequences.
///
/// Contract: the caller owns every returned [BattleSequenceFrames] and must
/// release it with `dispose()`. On failure the loader disposes anything it had
/// already decoded before rethrowing, so a failed load never leaks images.
abstract interface class BattleSequenceLoader {
  /// The looping purple grid that fills the battle stage.
  Future<BattleSequenceFrames> loadBattleBackground();

  /// The 46-frame battle-box entrance flourish.
  Future<BattleSequenceFrames> loadBattleBox();
}

/// Reads the supplied sequences from the bundled assets.
///
/// Memory strategy: the background authors 100 frames at 640x480 (about 120 MB
/// decoded) and the box authors 46 frames at 1280x960 (about 226 MB). Neither
/// fits comfortably on a phone, so the background keeps every third frame
/// (preserving roughly 24 fps playback timing at 8 fps) and decodes at 480 px
/// wide, and the box decodes at 320 px wide. That brings the whole battle stage
/// to roughly 37 MB of decoded pixels, released when the battle route closes.
final class AssetBattleSequenceLoader implements BattleSequenceLoader {
  const AssetBattleSequenceLoader();

  /// Authored background frame count (`BBS_1.png` .. `BBS_100.png`).
  static const int backgroundFrameCount = 100;

  /// Keep one frame out of every three.
  static const int backgroundFrameStep = 3;

  /// Decoded width of a background frame (4:3, so 480x360).
  static const int backgroundDecodeWidth = 480;

  /// Source frames are authored at 24 fps; sampling every third keeps the
  /// original timing.
  static const Duration backgroundFrameDuration = Duration(milliseconds: 125);

  /// Authored box frame count (`BBS_0001.png` .. `BBS_0046.png`).
  static const int boxFrameCount = 46;

  /// Decoded width of a box frame (4:3, so 320x240).
  static const int boxDecodeWidth = 320;

  /// The flourish runs for about 1.15 seconds.
  static const Duration boxFrameDuration = Duration(milliseconds: 25);

  @override
  Future<BattleSequenceFrames> loadBattleBackground() {
    return _load(
      id: 'battle_background',
      count: backgroundFrameCount,
      step: backgroundFrameStep,
      decodeWidth: backgroundDecodeWidth,
      frameDuration: backgroundFrameDuration,
      pathFor: (index) =>
          '${AppAssets.battleBackgroundDirectory}/BBS_${index + 1}.png',
    );
  }

  @override
  Future<BattleSequenceFrames> loadBattleBox() {
    return _load(
      id: 'battle_box',
      count: boxFrameCount,
      step: 1,
      decodeWidth: boxDecodeWidth,
      frameDuration: boxFrameDuration,
      pathFor: (index) {
        final number = (index + 1).toString().padLeft(4, '0');
        return '${AppAssets.battleBoxDirectory}/BBS_$number.png';
      },
    );
  }

  Future<BattleSequenceFrames> _load({
    required String id,
    required int count,
    required int step,
    required int decodeWidth,
    required Duration frameDuration,
    required String Function(int index) pathFor,
  }) async {
    final images = <ui.Image>[];
    try {
      for (var index = 0; index < count; index += step) {
        images.add(await _decode(pathFor(index), decodeWidth));
      }
      return BattleSequenceFrames(
        id: id,
        frames: images,
        frameDuration: frameDuration,
      );
    } catch (_) {
      for (final image in images) {
        image.dispose();
      }
      // Ownership never moved: the aggregate was never constructed.
      images.clear();
      rethrow;
    }
  }

  Future<ui.Image> _decode(String assetPath, int targetWidth) async {
    final data = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      targetWidth: targetWidth,
    );
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }
}
