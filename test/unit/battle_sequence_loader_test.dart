import 'dart:ui' as ui;

import 'package:echoes_of_logic/services/assets/battle_sequence_frames.dart';
import 'package:echoes_of_logic/services/assets/battle_sequence_loader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the authored battle sequences load from the bundle', (
    tester,
  ) async {
    const loader = AssetBattleSequenceLoader();

    final background = (await tester.runAsync(loader.loadBattleBackground))!;
    final box = (await tester.runAsync(loader.loadBattleBox))!;

    addTearDown(background.dispose);
    addTearDown(box.dispose);

    // One frame in three of the 100 authored background frames.
    expect(background.frameCount, 34);
    expect(background.frames.first.width, 480);
    expect(background.frames.first.height, 360);
    expect(
      background.totalDuration,
      const Duration(milliseconds: 125) * 34,
      reason: 'sampling must preserve the authored playback timing',
    );

    // Every authored box frame is kept so the flourish stays smooth.
    expect(box.frameCount, 46);
    expect(box.frames.first.width, 320);
    expect(box.frames.first.height, 240);

    // Progress is clamped to the strip at both ends.
    expect(background.frameAtProgress(0), same(background.frames.first));
    expect(background.frameAtProgress(1), same(background.frames.last));

    // The decoded budget stays far below a naive full-resolution decode.
    final backgroundBytes = background.frameCount * 480 * 360 * 4;
    final boxBytes = box.frameCount * 320 * 240 * 4;
    expect(backgroundBytes + boxBytes, lessThan(45 * 1024 * 1024));
  });

  test('a strip requires a name, frames and a positive frame duration', () {
    expect(
      () => BattleSequenceFrames(
        id: '  ',
        frames: <ui.Image>[],
        frameDuration: const Duration(milliseconds: 10),
      ),
      throwsArgumentError,
    );
    expect(
      () => BattleSequenceFrames(
        id: 'empty',
        frames: <ui.Image>[],
        frameDuration: const Duration(milliseconds: 10),
      ),
      throwsArgumentError,
    );
    expect(
      () => BattleSequenceFrames(
        id: 'no-duration',
        frames: <ui.Image>[],
        frameDuration: Duration.zero,
      ),
      throwsArgumentError,
    );
  });
}
