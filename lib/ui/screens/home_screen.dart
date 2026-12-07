import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../app/providers/app_providers.dart';
import '../../app/providers/game_providers.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/app_routes.dart';
import '../../features/save/application/save_controller.dart';
import '../theme/app_theme.dart';
import '../theme/pixel_text.dart';
import '../widgets/opening_sequence.dart';

/// Main menu, preceded by the twelve-second opening sequence on first launch.
///
/// The three title cards take four seconds each; the looping menu video fades in
/// as the last card leaves and the title and START GAME button follow over the
/// final half second. The opening is remembered in
/// [openingSequenceCompletedProvider] so returning from the game does not replay
/// it. The soundtrack keeps playing through the opening and the menu until
/// START GAME is pressed.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  static const double _introSeconds = OpeningSequence.durationSeconds;

  late final AnimationController _intro;
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _showIntro = false;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: Duration(seconds: _introSeconds.round()),
    );
    _showIntro = !ref.read(openingSequenceCompletedProvider);
    if (_showIntro) {
      _intro.forward().whenComplete(_finishIntro);
    }
    unawaited(_loadVideo());
  }

  Future<void> _loadVideo() async {
    final controller = VideoPlayerController.asset(
      AppAssets.menuVideo,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _video = controller;
    try {
      await controller.initialize();
      if (!mounted) {
        return;
      }
      await controller.setLooping(true);
      await controller.setVolume(0);
      await controller.play();
      if (!mounted) {
        return;
      }
      setState(() => _videoReady = true);
    } catch (_) {
      // Playback unavailable on this host: the menu stays on black.
    }
  }

  void _finishIntro() {
    if (!mounted) {
      return;
    }
    ref.read(openingSequenceCompletedProvider.notifier).complete();
    setState(() => _showIntro = false);
  }

  Future<void> _handleStart() async {
    if (_starting || _showIntro) {
      return;
    }
    setState(() => _starting = true);
    await ref.read(saveControllerProvider.notifier).startNewGame();
    await ref.read(openingSoundtrackProvider).fadeOut();
    if (!mounted) {
      return;
    }
    context.go(AppRoutes.game);
  }

  double get _introSecondsNow =>
      _showIntro ? _intro.value * _introSeconds : _introSeconds;

  @override
  void dispose() {
    _intro.dispose();
    final video = _video;
    _video = null;
    if (video != null) {
      unawaited(
        video.dispose().then<void>(
          (_) {},
          onError: (Object _, StackTrace _) {},
        ),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final videoOpacity = _showIntro
        ? openingRamp(
            _introSecondsNow,
            OpeningSequence.menuRevealSeconds,
            _introSeconds,
          )
        : 1.0;
    final menuOpacity = _showIntro
        ? openingRamp(
            _introSecondsNow,
            OpeningSequence.menuChromeSeconds,
            _introSeconds,
          )
        : 1.0;

    final pendingSyncCount = ref
        .watch(cloudSyncControllerProvider)
        .pendingCount;
    final signedInUsername = ref.watch(authControllerProvider)?.username;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AnimatedBuilder(
            animation: _intro,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                _MenuVideo(controller: _video, ready: _videoReady),
                const _MenuScrim(),
              ],
            ),
            builder: (context, child) =>
                Opacity(opacity: videoOpacity, child: child),
          ),
          AnimatedBuilder(
            animation: _intro,
            builder: (context, _) => Center(
              child: IgnorePointer(
                ignoring: _showIntro || _starting,
                child: Opacity(
                  opacity: menuOpacity,
                  child: _MenuContent(
                    onStart: () => unawaited(_handleStart()),
                    onOnlineHub: () => context.push(AppRoutes.online),
                    pendingSyncCount: pendingSyncCount,
                    signedInUsername: signedInUsername,
                  ),
                ),
              ),
            ),
          ),
          if (_showIntro)
            Positioned.fill(child: OpeningSequence(timeline: _intro)),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _starting ? 1 : 0,
                duration: const Duration(milliseconds: 600),
                child: const ColoredBox(color: Colors.black),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuVideo extends StatelessWidget {
  const _MenuVideo({required this.controller, required this.ready});

  final VideoPlayerController? controller;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final video = controller;
    if (video == null || !ready) {
      return const ColoredBox(color: Colors.black);
    }
    final size = video.value.size;

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: VideoPlayer(video),
        ),
      ),
    );
  }
}

/// Darkens the top and bottom of the video so the title and button stay legible.
class _MenuScrim extends StatelessWidget {
  const _MenuScrim();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xB3000000),
            Color(0x00000000),
            Color(0xD9000000),
          ],
          stops: <double>[0, 0.45, 1],
        ),
      ),
    );
  }
}

class _MenuContent extends StatelessWidget {
  const _MenuContent({
    required this.onStart,
    required this.onOnlineHub,
    required this.pendingSyncCount,
    required this.signedInUsername,
  });

  final VoidCallback onStart;
  final VoidCallback onOnlineHub;
  final int pendingSyncCount;
  final String? signedInUsername;

  @override
  Widget build(BuildContext context) {
    final badge = pendingSyncCount > 0 ? '$pendingSyncCount' : signedInUsername;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'ECHOES OF LOGIC',
              textAlign: TextAlign.center,
              style: PixelText.of(
                size: 30,
                color: AppColors.parchment,
                letterSpacing: 4,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 40),
          _StartButton(onPressed: onStart),
          const SizedBox(height: 16),
          _OnlineHubButton(onPressed: onOnlineHub, badge: badge),
        ],
      ),
    );
  }
}

class _OnlineHubButton extends StatelessWidget {
  const _OnlineHubButton({required this.onPressed, required this.badge});

  final VoidCallback onPressed;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            border: Border.all(color: AppColors.parchment, width: 3),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('home-online-hub-button'),
              onTap: onPressed,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 36, vertical: 18),
                child: Text(
                  'ONLINE HUB',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.parchment,
                    letterSpacing: 2,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (badge != null && badge!.isNotEmpty)
          Positioned(
            top: -8,
            right: -8,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.ember,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    color: AppColors.voidBlack,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StartButton extends StatelessWidget {
  const _StartButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        border: Border.all(color: AppColors.parchment, width: 3),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('start-game-button'),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 18),
            child: Text(
              'START GAME',
              style: PixelText.of(
                size: 14,
                color: AppColors.parchment,
                letterSpacing: 2,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
