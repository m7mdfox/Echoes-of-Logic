import 'package:flutter/material.dart';

import '../../core/constants/app_assets.dart';
import '../theme/app_theme.dart';
import '../theme/pixel_text.dart';

/// The opening's title cards, drawn over black on top of the main menu.
///
/// [timeline] runs from 0 to 1 over ten seconds. The first three cards occupy
/// the first 7.5 seconds; the black backdrop then fades away as the menu video
/// is revealed underneath.
class OpeningSequence extends StatelessWidget {
  const OpeningSequence({super.key, required this.timeline});

  /// Total opening duration, shared with the menu's video reveal.
  static const double durationSeconds = 10;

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
        final credits = openingCardOpacity(
          seconds,
          fadeInStart: 0.1,
          fadeInEnd: 0.7,
          fadeOutStart: 1.9,
          fadeOutEnd: 2.5,
        );
        final inspiration = openingCardOpacity(
          seconds,
          fadeInStart: 2.6,
          fadeInEnd: 3.1,
          fadeOutStart: 4.4,
          fadeOutEnd: 5,
        );
        final oneshot = openingCardOpacity(
          seconds,
          fadeInStart: 5.1,
          fadeInEnd: 5.6,
          fadeOutStart: 6.9,
          fadeOutEnd: 7.5,
        );

        return IgnorePointer(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // The black backdrop covers the menu video until the OneShot card
              // exits, then yields to it so the video and menu fade in without
              // an extra black gap.
              Opacity(
                opacity: seconds <= 7.5
                    ? 1.0
                    : 1.0 - openingRamp(seconds, 7.5, durationSeconds),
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Inspired by:',
          textAlign: TextAlign.center,
          style: PixelText.of(size: 13, letterSpacing: 2),
        ),
        const SizedBox(height: 24),
        // The supplied wordmark is transparent black lettering, tinted white so
        // it stays visible on the black screen.
        ColorFiltered(
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          child: Image.asset(
            AppAssets.deltaruneLogo,
            height: 104,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.none,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'By Toby Fox',
          textAlign: TextAlign.center,
          style: PixelText.of(
            size: 10,
            color: AppColors.parchment,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}

class _OneshotContent extends StatelessWidget {
  const _OneshotContent();

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.62;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: maxHeight),
      child: Image.asset(
        AppAssets.oneshotLogo,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}
