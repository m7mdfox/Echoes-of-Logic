import 'package:echoes_of_logic/game/scene/scene_fade.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SceneFade createFade() => SceneFade(
    fadeOutDuration: const Duration(milliseconds: 200),
    fadeInDuration: const Duration(milliseconds: 100),
  );

  test('starts idle and transparent', () {
    final fade = createFade();

    expect(fade.phase, SceneFadePhase.idle);
    expect(fade.opacity, 0);
    expect(fade.isActive, isFalse);
  });

  test('fades out to full black and waits for the scene switch', () {
    final fade = createFade()..start();

    expect(fade.phase, SceneFadePhase.fadingOut);
    expect(fade.isActive, isTrue);

    fade.update(0.1);
    expect(fade.opacity, closeTo(0.5, 1e-9));
    expect(fade.isAwaitingScene, isFalse);

    fade.update(0.1);
    expect(fade.opacity, 1);
    expect(fade.isAwaitingScene, isTrue);

    // The black hold does not move the opacity.
    fade.update(1);
    expect(fade.opacity, 1);
    expect(fade.isAwaitingScene, isTrue);
  });

  test('fades in from full black back to idle', () {
    final fade = createFade()
      ..start()
      ..update(0.2);
    expect(fade.isAwaitingScene, isTrue);

    fade.reveal();
    expect(fade.phase, SceneFadePhase.fadingIn);
    expect(fade.opacity, 1);

    fade.update(0.05);
    expect(fade.opacity, closeTo(0.5, 1e-9));

    fade.update(0.05);
    expect(fade.opacity, 0);
    expect(fade.phase, SceneFadePhase.idle);
    expect(fade.isActive, isFalse);
  });

  test('cancel fades back in from the current opacity', () {
    final fade = createFade()..start();
    fade.update(0.05);
    expect(fade.opacity, closeTo(0.25, 1e-9));

    fade.cancel();
    expect(fade.phase, SceneFadePhase.fadingIn);
    expect(fade.opacity, closeTo(0.25, 1e-9));

    fade.update(0.1);
    expect(fade.opacity, 0);
    expect(fade.phase, SceneFadePhase.idle);
  });

  test('ignores a second start while a transition is running', () {
    final fade = createFade()..start();
    fade.update(0.1);

    fade.start();

    expect(fade.phase, SceneFadePhase.fadingOut);
    expect(fade.opacity, closeTo(0.5, 1e-9));
  });

  test('ignores non-finite and non-positive deltas', () {
    final fade = createFade()..start();

    fade.update(-1);
    fade.update(0);
    fade.update(double.nan);
    fade.update(double.infinity);

    expect(fade.opacity, 0);
    expect(fade.phase, SceneFadePhase.fadingOut);
  });

  test('rejects non-positive durations', () {
    expect(
      () => SceneFade(fadeOutDuration: Duration.zero),
      throwsArgumentError,
    );
    expect(
      () => SceneFade(fadeInDuration: const Duration(milliseconds: -1)),
      throwsArgumentError,
    );
  });
}
