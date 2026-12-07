import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_assets.dart';
import '../theme/pixel_text.dart';

/// The opening's title cards, drawn over black on top of the main menu.
///
/// [timeline] runs from 0 to 1 over twelve seconds. Each of the three cards owns
/// a four-second slot, transitions included; the black backdrop then fades away
/// as the menu video is revealed underneath.
class OpeningSequence extends StatelessWidget {
  const OpeningSequence({super.key, required this.timeline});

  /// Total opening duration, shared with the menu's video reveal.
  static const double durationSeconds = 12;

  /// How long each title card owns the screen, transitions included.
  static const double cardSeconds = durationSeconds / 3;

  /// Start of the reveal that hands the screen over to the menu video.
  static const double menuRevealSeconds = 11.3;

  /// Start of the menu chrome fading in over the revealed video.
  static const double menuChromeSeconds = 11.5;

  static const Key creditsKey = Key('opening-credits');
  static const Key inspirationKey = Key('opening-inspiration');
  static const Key oneshotKey = Key('opening-oneshot');

  final Animation<double> timeline;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: timeline,
      builder: (context, _) {
        final seconds = timeline.value * durationSeconds;
        // Each card's fades live inside its own slot, so the transitions do not
        // add dead time between the screens.
        final credits = openingCardOpacity(
          seconds,
          fadeInStart: 0.1,
          fadeInEnd: 0.7,
          fadeOutStart: 3.4,
          fadeOutEnd: 4,
        );
        final inspiration = openingCardOpacity(
          seconds,
          fadeInStart: 4.1,
          fadeInEnd: 4.7,
          fadeOutStart: 7.4,
          fadeOutEnd: 8,
        );
        final oneshot = openingCardOpacity(
          seconds,
          fadeInStart: 8.1,
          fadeInEnd: 8.7,
          fadeOutStart: 11.3,
          fadeOutEnd: 11.9,
        );

        return IgnorePointer(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // The black backdrop covers the menu video until the OneShot card
              // exits, then yields to it so the video and menu fade in without
              // an extra black gap.
              Opacity(
                opacity: seconds <= menuRevealSeconds
                    ? 1.0
                    : 1.0 -
                          openingRamp(
                            seconds,
                            menuRevealSeconds,
                            durationSeconds,
                          ),
                child: const ColoredBox(color: Colors.black),
              ),
              if (credits > 0)
                Opacity(
                  opacity: credits,
                  child: const _OpeningCard(
                    key: creditsKey,
                    child: _CreditsContent(),
                  ),
                ),
              if (inspiration > 0)
                Opacity(
                  opacity: inspiration,
                  child: const _OpeningCard(
                    key: inspirationKey,
                    child: _InspirationContent(),
                  ),
                ),
              if (oneshot > 0)
                Opacity(
                  opacity: oneshot,
                  child: const _OpeningCard(
                    key: oneshotKey,
                    child: _OneshotContent(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Linear 0→1 ramp of [seconds] across [start]–[end].
double openingRamp(double seconds, double start, double end) {
  if (seconds <= start) {
    return 0;
  }
  if (seconds >= end) {
    return 1;
  }
  return (seconds - start) / (end - start);
}

/// Opacity of a card that fades in, holds and fades out at the given times.
double openingCardOpacity(
  double seconds, {
  required double fadeInStart,
  required double fadeInEnd,
  required double fadeOutStart,
  required double fadeOutEnd,
}) {
  if (seconds <= fadeInStart || seconds >= fadeOutEnd) {
    return 0;
  }
  if (seconds < fadeInEnd) {
    return (seconds - fadeInStart) / (fadeInEnd - fadeInStart);
  }
  if (seconds > fadeOutStart) {
    return (fadeOutEnd - seconds) / (fadeOutEnd - fadeOutStart);
  }
  return 1;
}

class _OpeningCard extends StatelessWidget {
  const _OpeningCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: child,
      ),
    );
  }
}

class _CreditsContent extends StatelessWidget {
  const _CreditsContent();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Made by:',
          textAlign: TextAlign.center,
          style: PixelText.of(size: 16, letterSpacing: 2),
        ),
        const SizedBox(height: 28),
        Text(
          'Mohammed Mostafa\nHussein Mostafa\nYasmine Shehata',
          textAlign: TextAlign.center,
          style: PixelText.of(
            size: 10,
            color: Colors.white,
            letterSpacing: 1,
            height: 2.8,
          ),
        ),
      ],
    );
  }
}

class _InspirationContent extends StatelessWidget {
  const _InspirationContent();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Leave room for the two text lines; the cover is drawn untouched, with
        // no tint, no crop and no stretching.
        final available = math.max(0.0, constraints.maxHeight - 110);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Inspired from:',
              textAlign: TextAlign.center,
              style: PixelText.of(size: 13, letterSpacing: 2),
            ),
            const SizedBox(height: 18),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.min(constraints.maxWidth, 560),
                maxHeight: available,
              ),
              child: Image.asset(
                AppAssets.deltaruneCover,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.none,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'By Toby Fox',
              textAlign: TextAlign.center,
              style: PixelText.of(size: 10, letterSpacing: 1),
            ),
          ],
        );
      },
    );
  }
}

class _OneshotContent extends StatelessWidget {
  const _OneshotContent();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Leave room for the two text lines, then keep the artwork square.
        final available = constraints.maxHeight - 110;
        final artSide = math.max(
          0.0,
          math.min(math.min(constraints.maxWidth, available), 240.0),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Inspired from:',
              textAlign: TextAlign.center,
              style: PixelText.of(size: 13, letterSpacing: 2),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: artSide,
              width: artSide,
              child: Image.asset(
                AppAssets.oneshotLogo,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'By Future Cat',
              textAlign: TextAlign.center,
              style: PixelText.of(size: 10, letterSpacing: 1),
            ),
          ],
        );
      },
    );
  }
}
