import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../app/providers/app_providers.dart';
import '../../app/providers/game_providers.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/app_routes.dart';
import '../../features/save/application/save_controller.dart';
import '../overlays/settings_overlay.dart';
import '../theme/pixel_text.dart';
import '../widgets/opening_sequence.dart';

/// Main menu, preceded by the twelve-second opening sequence on first launch.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  static const double _introSeconds = OpeningSequence.durationSeconds;

  late final AnimationController _intro;
  late final AnimationController _ambient;
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _showIntro = false;
  bool _starting = false;
  bool _settingsOpen = false;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: Duration(seconds: _introSeconds.round()),
    );
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..forward();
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
      // Playback unavailable on this host: the menu stays on the painted backdrop.
    }
  }

  void _finishIntro() {
    if (!mounted) {
      return;
    }
    ref.read(openingSequenceCompletedProvider.notifier).complete();
    setState(() => _showIntro = false);
  }

  Future<void> _handleNewGame() async {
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

  Future<void> _handleContinue() async {
    if (_starting || _showIntro) {
      return;
    }
    setState(() => _starting = true);
    final ok = await ref
        .read(saveControllerProvider.notifier)
        .prepareContinue();
    if (!ok) {
      if (mounted) {
        setState(() => _starting = false);
      }
      return;
    }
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
    _ambient.dispose();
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
    final hasSave = ref.watch(hasSaveProvider).value ?? false;

    return Scaffold(
      backgroundColor: const Color(0xFF0D1321),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const ColoredBox(color: Color(0xFF0D1321)),
          AnimatedBuilder(
            animation: _ambient,
            builder: (context, _) => CustomPaint(
              painter: _TwilightBackdropPainter(_ambient.value),
              size: Size.infinite,
            ),
          ),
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
                    onNewGame: () => unawaited(_handleNewGame()),
                    onContinue: () => unawaited(_handleContinue()),
                    onOnlineHub: () => context.push(AppRoutes.online),
                    hasSave: hasSave,
                    pendingSyncCount: pendingSyncCount,
                    signedInUsername: signedInUsername,
                  ),
                ),
              ),
            ),
          ),
          if (_showIntro)
            Positioned.fill(child: OpeningSequence(timeline: _intro)),
          if (!_showIntro)
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: IconButton(
                    key: const Key('home-settings-button'),
                    tooltip: 'Settings',
                    onPressed: () => setState(() => _settingsOpen = true),
                    icon: const Icon(Icons.settings_outlined),
                    color: const Color(0xFFE6E2D3),
                  ),
                ),
              ),
            ),
          if (_settingsOpen)
            Positioned.fill(
              child: SettingsOverlay(
                onClose: () => setState(() => _settingsOpen = false),
              ),
            ),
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
      return const SizedBox.shrink();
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
            Color(0xCC0D1321),
            Color(0x220D1321),
            Color(0xEE0D1321),
          ],
          stops: <double>[0, 0.45, 1],
        ),
      ),
    );
  }
}

class _MenuContent extends StatelessWidget {
  const _MenuContent({
    required this.onNewGame,
    required this.onContinue,
    required this.onOnlineHub,
    required this.hasSave,
    required this.pendingSyncCount,
    required this.signedInUsername,
  });

  final VoidCallback onNewGame;
  final VoidCallback onContinue;
  final VoidCallback onOnlineHub;
  final bool hasSave;
  final int pendingSyncCount;
  final String? signedInUsername;

  @override
  Widget build(BuildContext context) {
    final badge = pendingSyncCount > 0 ? '$pendingSyncCount' : signedInUsername;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: <Color>[
                Color(0xFFFFE082),
                Color(0xFFD4A843),
                Color(0xFF8A6A12),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ).createShader(bounds),
            child: Text(
              'ECHOES OF LOGIC',
              textAlign: TextAlign.center,
              style:
                  PixelText.of(
                    size: 30,
                    color: Colors.white,
                    letterSpacing: 4,
                    height: 1.2,
                  ).copyWith(
                    shadows: const <Shadow>[
                      Shadow(
                        color: Color(0xFF000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                      Shadow(
                        color: Color(0xFF38BDF8),
                        blurRadius: 18,
                        offset: Offset(0, 0),
                      ),
                    ],
                  ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'THE SHATTERED AXIOMS',
            textAlign: TextAlign.center,
            style:
                PixelText.of(
                  size: 11,
                  color: const Color(0xFF38BDF8),
                  letterSpacing: 3,
                  height: 1.4,
                ).copyWith(
                  shadows: const <Shadow>[
                    Shadow(color: Color(0xFF0EA5E9), blurRadius: 14),
                  ],
                ),
          ),
          const SizedBox(height: 34),
          Container(
            width: 360,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xCC151E32), Color(0xDD0D1321)],
              ),
              border: Border.all(color: const Color(0xFFD4A843), width: 2),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _RpgButton(
                  key: const Key('start-game-button'),
                  label: 'NEW GAME',
                  icon: Icons.play_arrow_rounded,
                  colors: const <Color>[Color(0xFFD4A843), Color(0xFF8A6A12)],
                  onPressed: onNewGame,
                ),
                const SizedBox(height: 12),
                _RpgButton(
                  label: 'CONTINUE',
                  icon: Icons.history_edu_rounded,
                  colors: const <Color>[Color(0xFF34D399), Color(0xFF0F766E)],
                  onPressed: hasSave ? onContinue : null,
                ),
                const SizedBox(height: 12),
                _OnlineHubButton(onPressed: onOnlineHub, badge: badge),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'v0.1.0 · Phase 10',
            style: PixelText.of(
              size: 8,
              color: const Color(0xFF8FA3AD),
              letterSpacing: 1.5,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _RpgButton extends StatelessWidget {
  const _RpgButton({
    super.key,
    required this.label,
    required this.icon,
    required this.colors,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: enabled
                ? colors
                : const <Color>[Color(0xFF374151), Color(0xFF1F2937)],
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFD4A843), width: 1.5),
          boxShadow: enabled
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x55D4A843),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ]
              : const <BoxShadow>[],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(icon, color: const Color(0xFFF8FAFC), size: 18),
                  const SizedBox(width: 10),
                  Text(
                    label,
                    style: PixelText.of(
                      size: 12,
                      color: const Color(0xFFF8FAFC),
                      letterSpacing: 2,
                      height: 1,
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
            gradient: const LinearGradient(
              colors: <Color>[Color(0xCC1E293B), Color(0xDD0F172A)],
            ),
            border: Border.all(color: const Color(0xFF38BDF8), width: 1.5),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('home-online-hub-button'),
              onTap: onPressed,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const Icon(
                      Icons.cloud_rounded,
                      color: Color(0xFF38BDF8),
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'ONLINE HUB',
                      style: PixelText.of(
                        size: 12,
                        color: const Color(0xFFE2E8F0),
                        letterSpacing: 2,
                        height: 1,
                      ),
                    ),
                  ],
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
                color: Color(0xFFC9A227),
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    color: Color(0xFF07090C),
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

class _TwilightBackdropPainter extends CustomPainter {
  const _TwilightBackdropPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final horizon = size.height * 0.72;

    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFF07111F),
          Color(0xFF12233F),
          Color(0xFF2B2640),
          Color(0xFF1A1226),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, sky);

    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, 0.35),
        radius: 0.75,
        colors: <Color>[
          const Color(0x6638BDF8),
          const Color(0x22D4A843),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, glowPaint);

    final horizonPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Colors.transparent,
          const Color(0x66D4A843),
          const Color(0xAA1A0F05),
        ],
        stops: const <double>[0.55, 0.82, 1],
      ).createShader(rect);
    canvas.drawRect(rect, horizonPaint);

    final starPaint = Paint()..color = const Color(0xCCF8FAFC);
    final rng = math.Random(42);
    for (var i = 0; i < 70; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * horizon;
      final twinkle = 0.45 + 0.55 * math.sin((progress * math.pi * 2) + i);
      starPaint.color = Color.lerp(
        const Color(0x22F8FAFC),
        const Color(0xCCF8FAFC),
        twinkle,
      )!;
      canvas.drawCircle(Offset(x, y), rng.nextDouble() * 1.4 + 0.4, starPaint);
    }

    final runePaint = Paint()
      ..color = const Color(0x5538BDF8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var i = 0; i < 6; i++) {
      final x = size.width * (0.12 + i * 0.15);
      final y = horizon - 40 + math.sin(progress * math.pi * 2 + i) * 8;
      final path = Path()
        ..moveTo(x, y - 12)
        ..lineTo(x + 8, y)
        ..lineTo(x, y + 12)
        ..lineTo(x - 8, y)
        ..close();
      canvas.drawPath(path, runePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TwilightBackdropPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
