import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/sprite.dart';
import 'package:flutter/widgets.dart';

import '../../features/characters/domain/body_animation_state.dart';
import '../../game/characters/character_animation_resources.dart';
import '../../services/assets/battle_sequence_frames.dart';
import '../../services/assets/enemy_art.dart';
import '../theme/app_theme.dart';

/// The protagonist's authored combat idle state.
///
/// [BodyAnimationState] is an open vocabulary, so the battle stage names the
/// manifest's `idle_battle` state here instead of widening the domain. The
/// manifest maps it to
/// `assets/images/characters/protagonist/animations/body/idle/idle_battle.json`
/// (`idle_battle.png`: six 36x38 frames, 100 ms each).
final BodyAnimationState kBattleIdleState = BodyAnimationState('idle_battle');

/// The protagonist's authored combat strike state (eight 63x50 frames).
final BodyAnimationState kBattleAttackState = BodyAnimationState('attack');

/// Resolves the animation the protagonist rests in during battle.
///
/// This is the authored `idle_battle` strip, loaded through the shared
/// character animation resources. It is the only resting animation the battle
/// draws: the overworld idle strips are never used on this stage.
SpriteAnimation? resolveBattleIdleAnimation(
  CharacterAnimationResources? resources,
) => resources?.bodyAnimation(kBattleIdleState);

/// The single protagonist animation visible in one battle frame.
///
/// The combat idle and the strike are mutually exclusive: while [attacking] the
/// strike is returned and the idle is not, and at every other moment the idle is
/// returned and the strike is not. Exactly one strip is therefore available to
/// paint, so the idle can never linger behind a strike or restart underneath it.
/// If the strike art is unavailable the idle stays up instead of the protagonist
/// vanishing.
SpriteAnimation? resolveVisibleBattleAnimation({
  required SpriteAnimation? idle,
  required SpriteAnimation? attack,
  required bool attacking,
}) => attacking ? (attack ?? idle) : idle;

/// Horizontal anchor of the protagonist's body inside an authored combat frame.
///
/// `idle_battle.png` frames are 36x38 and `attack.png` frames are 63x50, with
/// the strike arc filling the right of the canvas. Both strips were authored
/// with the feet on x 6..18 of their frame, so anchoring each on that 12 px foot
/// centre keeps the character planted when the state switches instead of
/// jumping sideways.
const double _attackBodyAnchorX = 12 / 63;
const double _idleBodyAnchorX = 12 / 36;

/// Authored size of the fully-formed box in the supplied box sequence.
const double _authoredBoxSize = 342;

/// Authored vertical centre of that box inside its 1280x960 canvas.
const double _authoredBoxCentreYFraction = 341 / 960;

/// Authored widths of the two battle idle frames.
///
/// The layout uses these to fit both party members side by side before the
/// painter applies the chosen whole-number scale.
const double _protagonistIdleWidth = 36;
const double _guardianIdleWidth = 53;

/// Responsive geometry for the full-landscape battle presentation.
///
/// The battle fills the whole viewport: there is no letterboxed stage. Every
/// element is positioned from the real screen size (and the device's safe area)
/// so a phone in landscape and a tablet get the same composition rather than the
/// same pixel rectangle. The dodge box keeps the simulation's authored aspect
/// ratio, and [arenaZoom] is the exact factor between world units and logical
/// pixels, so the rendered box and its collision rectangle can never disagree.
final class BattleLayout {
  BattleLayout._({
    required this.size,
    required this.unit,
    required this.inner,
    required this.topBand,
    required this.field,
    required this.hud,
    required this.arena,
    required this.arenaZoom,
    required this.tpMeter,
    required this.enemyPlate,
    required this.turnPlate,
    required this.outcome,
    required this.choice,
    required this.padSide,
    required this.protagonistAnchor,
    required this.guardianAnchor,
    required this.protagonistScale,
    required this.tutorial,
    required this.enemyCenter,
    required this.enemySize,
    required this.enemyMaxWidth,
  });

  /// Computes the battle geometry for a [size] viewport.
  ///
  /// [safeArea] is the device's padding (notches, system bars) and [boxSize] is
  /// the active attack pattern's collision box in world units.
  factory BattleLayout.compute({
    required Size size,
    EdgeInsets safeArea = EdgeInsets.zero,
    Size boxSize = const Size(240, 120),
  }) {
    final screen = Size(
      math.max(size.width, 1).toDouble(),
      math.max(size.height, 1).toDouble(),
    );
    final landscape = screen.width >= screen.height;

    // Type and touch targets follow the device's shortest side, so a tablet gets
    // a proportionally larger interface instead of a phone UI in one corner.
    final unit = (screen.shortestSide / 390).clamp(0.85, 2.4).toDouble();

    final inset = EdgeInsets.fromLTRB(
      safeArea.left + 8 * unit,
      safeArea.top + 6 * unit,
      safeArea.right + 8 * unit,
      safeArea.bottom + 6 * unit,
    );
    final inner = Rect.fromLTRB(
      inset.left,
      inset.top,
      math.max(inset.left + 60 * unit, screen.width - inset.right).toDouble(),
      math.max(inset.top + 60 * unit, screen.height - inset.bottom).toDouble(),
    );

    final gap = 6 * unit;
    final topBandHeight = math
        .min(
          (inner.height * 0.13).clamp(26 * unit, 82 * unit),
          inner.height * 0.24,
        )
        .toDouble();
    final hudHeight = math
        .min(
          (inner.height * (landscape ? 0.34 : 0.30)).clamp(
            96 * unit,
            210 * unit,
          ),
          inner.height * 0.55,
        )
        .toDouble();

    final topBand = Rect.fromLTRB(
      inner.left,
      inner.top,
      inner.right,
      inner.top + topBandHeight,
    );
    final hud = Rect.fromLTRB(
      inner.left,
      inner.bottom - hudHeight,
      inner.right,
      inner.bottom,
    );
    final fieldTop = topBand.bottom + gap;
    final field = Rect.fromLTRB(
      inner.left,
      fieldTop,
      inner.right,
      math.max(fieldTop + 40 * unit, hud.top - gap).toDouble(),
    );

    // The authored box is wide (2:1 for the shipped patterns). Fit it into the
    // battlefield band without ever distorting it.
    final safeBox = Size(
      math.max(boxSize.width, 1).toDouble(),
      math.max(boxSize.height, 1).toDouble(),
    );
    // Leave room on both sides for the party formation and the boss. The box
    // keeps its authored aspect ratio; only its overall size changes.
    final arenaMaxWidth = field.width * (landscape ? 0.38 : 0.62);
    final arenaMaxHeight = field.height * (landscape ? 0.70 : 0.84);
    final arenaZoom = math
        .max(
          0.3,
          math.min(
            arenaMaxWidth / safeBox.width,
            arenaMaxHeight / safeBox.height,
          ),
        )
        .toDouble();
    final arena = Rect.fromCenter(
      center: field.center,
      width: safeBox.width * arenaZoom,
      height: safeBox.height * arenaZoom,
    );

    // The TP meter is part of the battle chrome, so the party formation starts
    // to its right instead of standing behind it.
    final tpMeter = Rect.fromLTWH(
      inner.left,
      field.top + 4 * unit,
      24 * unit,
      math.min(field.height * 0.52, 168 * unit).toDouble(),
    );

    // Both party members stand on one ground line above the HUD. The available
    // width is measured from the authored idle frames so side-by-side sprites
    // never overlap at the selected whole-number scale.
    final groundY = (field.bottom - 10 * unit).toDouble();
    final playerLeft = (tpMeter.right + gap).toDouble();
    final playerRight = (arena.left - gap).toDouble();
    final availablePlayerWidth = math.max(0.0, playerRight - playerLeft);
    final heightScale = (field.height / 62).clamp(2.0, 6.0).roundToDouble();
    final widthScale = availablePlayerWidth <= gap
        ? 2.0
        : ((availablePlayerWidth - gap) /
                  (_protagonistIdleWidth + _guardianIdleWidth))
              .floorToDouble();
    final protagonistScale = math
        .min(heightScale, math.max(2.0, widthScale))
        .clamp(2.0, 6.0)
        .toDouble();

    // The protagonist's idle frame puts the feet 12 px from its left edge; the
    // Guardian's idle frame is centred on its feet. Anchoring on those points
    // keeps both sprites inside the player side of the battlefield.
    final protagonistAnchor = Offset(
      (playerLeft + 12 * protagonistScale).toDouble(),
      groundY,
    );
    final guardianAnchor = Offset(
      (playerRight - 26.5 * protagonistScale).toDouble(),
      groundY,
    );

    // The boss fills most of the enemy-side height. [enemyMaxWidth] is the
    // hard limit the painter uses so the sprite cannot cross into the arena or
    // leave the viewport.
    final enemyRegionLeft = (arena.right + gap).toDouble();
    final enemyMaxWidth = math
        .max(0.0, inner.right - enemyRegionLeft)
        .toDouble();
    final enemySize = (field.height * 0.82).clamp(72.0, 900.0).toDouble();
    final enemyCenter = Offset(
      ((enemyRegionLeft + inner.right) / 2).toDouble(),
      (groundY - 6 * unit).toDouble(),
    );

    // The first-battle hint sits in the free upper part of the player's column:
    // above the party, left of the dodge box and below the enemy plate, so it
    // never hides a health bar, a command or the arena itself.
    final tutorial = Rect.fromLTWH(
      playerLeft,
      field.top + gap,
      math.max(120.0, playerRight - playerLeft),
      math.min(field.height * 0.62, 96 * unit),
    );

    return BattleLayout._(
      size: screen,
      unit: unit,
      inner: inner,
      topBand: topBand,
      field: field,
      hud: hud,
      arena: arena,
      arenaZoom: arenaZoom,
      tpMeter: tpMeter,
      enemyPlate: Rect.fromLTRB(
        math
            .max(
              inner.left,
              inner.right - math.min(inner.width * 0.30, 360 * unit),
            )
            .toDouble(),
        topBand.top,
        inner.right,
        topBand.bottom,
      ),
      turnPlate: Rect.fromLTRB(
        inner.left,
        topBand.top,
        math
            .min(
              inner.right,
              inner.left + math.min(inner.width * 0.34, 260 * unit),
            )
            .toDouble(),
        topBand.bottom,
      ),
      outcome: Rect.fromCenter(
        center: Offset(screen.width / 2, field.center.dy),
        width: math.min(inner.width * 0.62, 460 * unit).toDouble(),
        height: (field.height * 0.8).clamp(140 * unit, 260 * unit).toDouble(),
      ),
      choice: Rect.fromLTRB(
        hud.left,
        math
            .max(
              field.top,
              hud.top - math.min(field.height * 0.6, 170 * unit) - gap,
            )
            .toDouble(),
        hud.right,
        hud.top - gap,
      ),
      padSide: math.min(hud.height, 132 * unit).toDouble(),
      protagonistAnchor: protagonistAnchor,
      guardianAnchor: guardianAnchor,
      protagonistScale: protagonistScale,
      tutorial: tutorial,
      enemyCenter: enemyCenter,
      enemySize: enemySize,
      enemyMaxWidth: enemyMaxWidth,
    );
  }

  /// Full viewport size in logical pixels.
  final Size size;

  /// UI scale derived from the device's shortest side.
  final double unit;

  /// Viewport minus the safe area and a small breathing margin.
  final Rect inner;

  /// Top band holding the turn chip and the enemy plate.
  final Rect topBand;

  /// Battlefield between the top band and the HUD.
  final Rect field;

  /// Bottom command/status band.
  final Rect hud;

  /// The dodge box exactly as it is drawn, in logical pixels.
  final Rect arena;

  /// World-units-to-pixels factor of the dodge arena.
  final double arenaZoom;

  /// Vertical TP meter on the left of the battlefield.
  final Rect tpMeter;

  final Rect enemyPlate;
  final Rect turnPlate;
  final Rect outcome;
  final Rect choice;

  /// Side of the reserved movement-pad region in the HUD.
  final double padSide;

  /// The protagonist's feet position on the lower-left player side.
  final Offset protagonistAnchor;

  /// The Guardian's feet position on the lower-right player side.
  final Offset guardianAnchor;

  /// Integer pixel scale shared by both party sprites.
  final double protagonistScale;

  /// Free block in the player's column used by the first-battle hint.
  final Rect tutorial;

  /// The boss's ground point on the right side of the battlefield.
  final Offset enemyCenter;

  /// Target height budget for the boss sprite.
  final double enemySize;

  /// Hard width limit for the boss sprite so it stays out of the arena.
  final double enemyMaxWidth;
}

/// Paints the looping purple grid behind the battle.
///
/// The authored sequence is used when it loaded; otherwise a static grid is
/// drawn so the stage never renders an empty black hole while assets decode. The
/// frame is cover-cropped (never stretched) to fill the whole viewport.
class BattleGridBackground extends StatefulWidget {
  const BattleGridBackground({super.key, required this.frames});

  /// Decoded sequence, or `null` while it is still loading or unavailable.
  final BattleSequenceFrames? frames;

  @override
  State<BattleGridBackground> createState() => _BattleGridBackgroundState();
}

class _BattleGridBackgroundState extends State<BattleGridBackground>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant BattleGridBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.frames != widget.frames) {
      _syncController();
    }
  }

  void _syncController() {
    _controller?.dispose();
    _controller = null;
    final frames = widget.frames;
    if (frames == null || frames.frameCount < 2) {
      return;
    }
    final controller = AnimationController(
      vsync: this,
      duration: frames.totalDuration,
    );
    _controller = controller;
    controller.repeat();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.expand(
        child: CustomPaint(
          painter: _GridPainter(frames: widget.frames, animation: _controller),
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({required this.frames, required this.animation})
    : super(repaint: animation);

  final BattleSequenceFrames? frames;
  final AnimationController? animation;

  static final Paint _backdropPaint = Paint()..color = const Color(0xFF05060A);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, _backdropPaint);

    final sequence = frames;
    final image = sequence?.frameAtProgress(animation?.value ?? 0);
    if (image == null) {
      _paintFallbackGrid(canvas, size);
    } else {
      // Cover-crop: scale by the larger factor and take the centred source
      // window, so the 4:3 artwork fills any landscape aspect ratio without
      // being stretched.
      final imageSize = Size(image.width.toDouble(), image.height.toDouble());
      final scale = math.max(
        size.width / imageSize.width,
        size.height / imageSize.height,
      );
      final source = Rect.fromCenter(
        center: imageSize.center(Offset.zero),
        width: size.width / scale,
        height: size.height / scale,
      );
      canvas.drawImageRect(
        image,
        source,
        rect,
        Paint()..filterQuality = FilterQuality.none,
      );
    }

    // Edge darkening and a bottom scrim keep the grid behind the interface
    // instead of competing with it.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          size.center(Offset.zero),
          size.width * 0.62,
          <Color>[const Color(0x00000000), const Color(0x99000000)],
          <double>[0.45, 1],
        ),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, size.height * 0.58),
          Offset(0, size.height),
          <Color>[const Color(0x00000000), const Color(0xD907090C)],
          <double>[0, 1],
        ),
    );
  }

  /// Static stand-in: the same dark field and violet grid the sequence shows.
  void _paintFallbackGrid(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = const Color(0xFF6C3BD1).withValues(alpha: 0.28)
      ..strokeWidth = 1;
    const spacing = 40.0;
    for (var x = spacing; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (var y = spacing; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      oldDelegate.frames != frames || oldDelegate.animation != animation;
}

/// Plays the authored battle-box flourish once, around the dodge box.
///
/// The sequence opens and closes on its own (its last frames are empty), so it
/// reads as the box forming around the arena rather than as a persistent frame.
class BattleBoxFlourish extends StatefulWidget {
  const BattleBoxFlourish({
    super.key,
    required this.frames,
    required this.field,
    required this.arena,
  });

  final BattleSequenceFrames? frames;
  final Rect field;
  final Rect arena;

  @override
  State<BattleBoxFlourish> createState() => _BattleBoxFlourishState();
}

class _BattleBoxFlourishState extends State<BattleBoxFlourish>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant BattleBoxFlourish oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.frames != widget.frames) {
      _controller?.dispose();
      _controller = null;
      _start();
    }
  }

  void _start() {
    final frames = widget.frames;
    if (frames == null || frames.frameCount < 2) {
      return;
    }
    final controller = AnimationController(
      vsync: this,
      duration: frames.totalDuration,
    );
    _controller = controller;
    controller.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox.expand(
        child: CustomPaint(
          painter: _FlourishPainter(
            frames: widget.frames,
            animation: _controller,
            field: widget.field,
            arena: widget.arena,
          ),
        ),
      ),
    );
  }
}

class _FlourishPainter extends CustomPainter {
  _FlourishPainter({
    required this.frames,
    required this.animation,
    required this.field,
    required this.arena,
  }) : super(repaint: animation);

  final BattleSequenceFrames? frames;
  final AnimationController? animation;
  final Rect field;
  final Rect arena;

  @override
  void paint(Canvas canvas, Size size) {
    final sequence = frames;
    final controller = animation;
    if (sequence == null || controller == null) {
      return;
    }
    final image = sequence.frameAtProgress(controller.value);
    final side = math.min(
      math.min(field.width, field.height) * 0.94,
      arena.width * 1.3,
    );
    final scale = side / _authoredBoxSize;
    canvas.save();
    canvas.translate(arena.center.dx, arena.center.dy);
    canvas.scale(scale);
    canvas.translate(
      -image.width / 2,
      -image.height * _authoredBoxCentreYFraction,
    );
    canvas.drawImage(
      image,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.none,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlourishPainter oldDelegate) =>
      oldDelegate.frames != frames ||
      oldDelegate.animation != animation ||
      oldDelegate.field != field ||
      oldDelegate.arena != arena;
}

/// Draws the recruited party on the left and the enemy on the right.
///
/// The protagonist and Guardian keep separate left/right slots on the player's
/// side; the Guardian is hidden until recruitment.
class BattleCombatants extends StatefulWidget {
  const BattleCombatants({
    super.key,
    required this.layout,
    required this.protagonist,
    this.guardian,
    required this.enemy,
    this.enemyAttacking = false,
    required this.attacking,
    this.guardianAttacking = false,
    required this.enemyHp,
    required this.playerHp,
    this.guardianHp,
    this.onAttackCompleted,
    this.onGuardianAttackCompleted,
    this.guardianActive = false,
  });

  final BattleLayout layout;

  /// Loaded protagonist animations, or `null` while they are still loading.
  final CharacterAnimationResources? protagonist;

  /// Loaded Guardian animations, or `null` while they are still loading.
  final CharacterAnimationResources? guardian;

  /// The encounter enemy's decoded sprite, or `null` while it decodes.
  final EnemyArt? enemy;

  /// Whether the enemy is casting during the dodge phase. Multi-pose sheets
  /// show their final (cast) pose; single-frame art ignores this flag.
  final bool enemyAttacking;

  /// Whether the protagonist is currently performing an attack.
  final bool attacking;

  /// Whether the Guardian is currently performing an attack.
  final bool guardianAttacking;

  /// Whether the Guardian is the active party member, driving formation.
  final bool guardianActive;

  /// Called when the authored strike finishes, so the stage can drop back to
  /// the combat idle.
  ///
  /// This component owns the strike clip's clock, so completion is reported on
  /// exactly the last authored frame instead of on a second, independent timer.
  final VoidCallback? onAttackCompleted;

  /// Called when the Guardian's authored strike finishes.
  final VoidCallback? onGuardianAttackCompleted;

  /// Live HP, used only to trigger the flinch feedback.
  final int enemyHp;
  final int playerHp;
  final int? guardianHp;

  @override
  State<BattleCombatants> createState() => _BattleCombatantsState();
}

class _BattleCombatantsState extends State<BattleCombatants>
    with TickerProviderStateMixin {
  late final AnimationController _attack = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final AnimationController _guardianAttack = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  late final AnimationController _formation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  /// Drives the authored six-frame battle idle.
  late final AnimationController _idleCycle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final AnimationController _guardianIdleCycle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat();
  late final AnimationController _enemyReaction = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final AnimationController _playerReaction = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final AnimationController _guardianReaction = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  SpriteAnimation? _idle;
  SpriteAnimation? _attackAnimation;
  SpriteAnimation? _guardianIdle;
  SpriteAnimation? _guardianAttackAnimation;

  @override
  void initState() {
    super.initState();
    _attack.addStatusListener(_handleStrikeStatus);
    _guardianAttack.addStatusListener(_handleGuardianStrikeStatus);
    _formation.value = widget.guardianActive ? 1.0 : 0.0;
    _resolveAnimations();
    _resolveGuardianAnimations();
  }

  @override
  void didUpdateWidget(covariant BattleCombatants oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.protagonist != widget.protagonist) {
      _resolveAnimations();
    }
    if (oldWidget.guardian != widget.guardian) {
      _resolveGuardianAnimations();
    }
    if (oldWidget.guardianActive != widget.guardianActive) {
      if (widget.guardianActive) {
        _formation.forward();
      } else {
        _formation.reverse();
      }
    }
    if (oldWidget.attacking != widget.attacking) {
      if (widget.attacking) {
        _startStrike();
      } else {
        _attack.stop();
        _attack.value = 0;
      }
    }
    if (oldWidget.guardianAttacking != widget.guardianAttacking) {
      if (widget.guardianAttacking) {
        _startGuardianStrike();
      } else {
        _guardianAttack.stop();
        _guardianAttack.value = 0;
      }
    }
    if (oldWidget.enemyHp != widget.enemyHp) {
      _enemyReaction.forward(from: 0);
    }
    if (oldWidget.playerHp != widget.playerHp) {
      _playerReaction.forward(from: 0);
    }
    if (oldWidget.guardianHp != widget.guardianHp &&
        widget.guardianHp != null) {
      _guardianReaction.forward(from: 0);
    }
  }

  void _resolveAnimations() {
    final resources = widget.protagonist;
    _idle = resolveBattleIdleAnimation(resources);
    _attackAnimation = resources?.bodyAnimation(kBattleAttackState);
    // One clock for the strike: the controller runs for the strip's authored
    // length, so its completion and the clip's last frame are the same moment.
    final strikeDuration = _authoredDuration(_attackAnimation);
    if (strikeDuration != null) {
      _attack.duration = strikeDuration;
    }
    _syncIdleCycle();
    if (widget.attacking) {
      _startStrike();
    }
  }

  void _resolveGuardianAnimations() {
    final resources = widget.guardian;
    _guardianIdle = resolveBattleIdleAnimation(resources);
    _guardianAttackAnimation = resources?.bodyAnimation(kBattleAttackState);
    final strikeDuration = _authoredDuration(_guardianAttackAnimation);
    if (strikeDuration != null) {
      _guardianAttack.duration = strikeDuration;
    }
    _syncGuardianIdleCycle();
    if (widget.guardianAttacking) {
      _startGuardianStrike();
    }
  }

  void _startGuardianStrike() {
    final strike = _guardianAttackAnimation;
    if (strike == null || strike.frames.isEmpty) {
      _reportMissingGuardianStrike();
      return;
    }
    _guardianAttack.forward(from: 0);
  }

  void _handleGuardianStrikeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.onGuardianAttackCompleted?.call();
    }
  }

  void _reportMissingGuardianStrike() {
    final onCompleted = widget.onGuardianAttackCompleted;
    if (onCompleted == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        onCompleted();
      }
    });
  }

  void _syncGuardianIdleCycle() {
    final idle = _guardianIdle;
    _guardianIdleCycle.stop();
    _guardianIdleCycle.value = 0;
    if (idle == null || idle.frames.length < 2) {
      return;
    }
    final cycle = _authoredDuration(idle);
    if (cycle != null) {
      _guardianIdleCycle.duration = cycle;
    }
    _guardianIdleCycle.repeat();
  }

  /// Starts the strike, or reports it as finished at once when there is no
  /// strike art, so the stage never waits on an animation that cannot play.
  void _startStrike() {
    final strike = _attackAnimation;
    if (strike == null || strike.frames.isEmpty) {
      _reportMissingStrike();
      return;
    }
    _attack.forward(from: 0);
  }

  void _handleStrikeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.onAttackCompleted?.call();
    }
  }

  void _reportMissingStrike() {
    final onCompleted = widget.onAttackCompleted;
    if (onCompleted == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        onCompleted();
      }
    });
  }

  /// Total authored play time of [animation], or `null` when it has none.
  ///
  /// [SpriteAnimation] only exposes per-frame step times, so a clip's length is
  /// the sum of its frames.
  static Duration? _authoredDuration(SpriteAnimation? animation) {
    if (animation == null || animation.frames.isEmpty) {
      return null;
    }
    final seconds = animation.frames.fold<double>(
      0,
      (total, frame) => total + frame.stepTime,
    );
    if (seconds <= 0) {
      return null;
    }
    return Duration(microseconds: (seconds * 1000000).round());
  }

  /// Matches the idle loop to the authored frame durations, so the strip plays
  /// at the speed it was drawn for and every frame is shown.
  ///
  /// The loop keeps its phase while a strike is on screen (it is simply not
  /// painted), so dropping back to idling resumes the same pose instead of
  /// snapping to frame 0.
  void _syncIdleCycle() {
    final idle = _idle;
    _idleCycle.stop();
    _idleCycle.value = 0;
    if (idle == null || idle.frames.length < 2) {
      // A single-frame resting pose needs no loop; the painter draws frame 0.
      return;
    }
    final cycle = _authoredDuration(idle);
    if (cycle != null) {
      _idleCycle.duration = cycle;
    }
    _idleCycle.repeat();
  }

  @override
  void dispose() {
    _attack.removeStatusListener(_handleStrikeStatus);
    _guardianAttack.removeStatusListener(_handleGuardianStrikeStatus);
    _attack.dispose();
    _guardianAttack.dispose();
    _idleCycle.dispose();
    _guardianIdleCycle.dispose();
    _guardianReaction.dispose();
    _formation.dispose();
    _pulse.dispose();
    _enemyReaction.dispose();
    _playerReaction.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.expand(
        child: CustomPaint(
          painter: _CombatantsPainter(
            layout: widget.layout,
            enemy: widget.enemy,
            enemyAttacking: widget.enemyAttacking,
            idle: _idle,
            attack: _attackAnimation,
            attacking: widget.attacking,
            attackAnimation: _attack,
            idleCycle: _idleCycle,
            guardianIdle: _guardianIdle,
            guardianAttack: _guardianAttackAnimation,
            guardianAttacking: widget.guardianAttacking,
            guardianAttackAnimation: _guardianAttack,
            guardianIdleCycle: _guardianIdleCycle,
            formation: _formation,
            guardianReaction: _guardianReaction,
            pulseAnimation: _pulse,
            enemyReaction: _enemyReaction,
            playerReaction: _playerReaction,
          ),
        ),
      ),
    );
  }
}

/// Selects the visible enemy pose for a multi-frame sheet.
///
/// The last frame is the authored cast pose; the earlier frames cycle as a
/// slow idle. A single-frame enemy always keeps pose 0.
int _enemyFrameIndex({
  required int frameCount,
  required bool attacking,
  required double elapsed,
}) {
  if (frameCount <= 1) {
    return 0;
  }
  if (attacking) {
    return frameCount - 1;
  }
  return (elapsed / 0.65).floor() % (frameCount - 1);
}

class _CombatantsPainter extends CustomPainter {
  _CombatantsPainter({
    required this.layout,
    required this.enemy,
    required this.enemyAttacking,
    required this.idle,
    required this.attack,
    required this.attacking,
    required this.attackAnimation,
    required this.idleCycle,
    required this.guardianIdle,
    required this.guardianAttack,
    required this.guardianAttacking,
    required this.guardianAttackAnimation,
    required this.guardianIdleCycle,
    required this.formation,
    required this.guardianReaction,
    required this.pulseAnimation,
    required this.enemyReaction,
    required this.playerReaction,
  }) : super(
         repaint: Listenable.merge(<Listenable>[
           attackAnimation,
           idleCycle,
           guardianAttackAnimation,
           guardianIdleCycle,
           formation,
           guardianReaction,
           pulseAnimation,
           enemyReaction,
           playerReaction,
         ]),
       );

  final BattleLayout layout;
  final EnemyArt? enemy;
  final bool enemyAttacking;
  final SpriteAnimation? idle;
  final SpriteAnimation? attack;
  final bool attacking;
  final AnimationController attackAnimation;
  final AnimationController idleCycle;
  final SpriteAnimation? guardianIdle;
  final SpriteAnimation? guardianAttack;
  final bool guardianAttacking;
  final AnimationController guardianAttackAnimation;
  final AnimationController guardianIdleCycle;
  final Animation<double> formation;
  final AnimationController guardianReaction;
  final AnimationController pulseAnimation;
  final AnimationController enemyReaction;
  final AnimationController playerReaction;

  static final Paint _shadow = Paint()..color = const Color(0x66000000);
  static final Paint _tint = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(
      Color(0xFFFF3B3B),
      BlendMode.srcATop,
    );

  @override
  void paint(Canvas canvas, Size size) {
    final elapsed = pulseAnimation.value * 2.6;
    _paintEnemy(canvas, elapsed);
    // Both party members keep their left/right side of the formation. The
    // inactive member steps slightly back (up the plane) while the active one
    // holds the front ground line, so a turn change reads without swapping
    // the two characters across the battlefield.
    final formationValue = formation.value;
    final behindLift = 4 * layout.unit;
    final protagonistAnchor = Offset(
      layout.protagonistAnchor.dx,
      layout.protagonistAnchor.dy - behindLift * formationValue,
    );
    final guardianAnchor = Offset(
      layout.guardianAnchor.dx,
      layout.guardianAnchor.dy - behindLift * (1 - formationValue),
    );
    final guardianInFront = formationValue >= 0.5;
    if (guardianInFront) {
      _paintProtagonist(canvas, protagonistAnchor);
      _paintGuardian(canvas, guardianAnchor);
    } else {
      _paintGuardian(canvas, guardianAnchor);
      _paintProtagonist(canvas, protagonistAnchor);
    }
  }

  void _paintEnemy(Canvas canvas, double elapsed) {
    final side = layout.enemySize;
    final centre = layout.enemyCenter;
    // The boss is much taller than the party, so its shadow sits at the ground
    // point and the sprite grows upward from there.
    canvas.drawOval(
      Rect.fromCenter(center: centre, width: side * 0.56, height: side * 0.12),
      _shadow,
    );

    // A short flinch when the enemy loses HP makes the strike readable.
    final reaction = enemyReaction.value;
    final shake = reaction == 0
        ? 0.0
        : math.sin(reaction * math.pi * 8) * (1 - reaction) * 8 * layout.unit;

    final art = enemy;
    if (art == null) {
      // Neutral slot while the sprite decodes. No stand-in enemy art is drawn:
      // the Watercooler is either its authored sprite or a plain silhouette.
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(centre.dx + shake, centre.dy),
          width: side * 0.32,
          height: side * 0.58,
        ),
        Paint()..color = const Color(0x1AFFFFFF),
      );
      return;
    }

    // Multi-pose sheets cycle their idle poses and hold the final pose while
    // casting. Single-frame art always draws frame 0.
    final source = art.frameAt(
      _enemyFrameIndex(
        frameCount: art.frames.length,
        attacking: enemyAttacking,
        elapsed: elapsed,
      ),
    );
    // Whole-number scaling keeps the authored pixel grid intact. The height
    // budget makes the boss dominant; the width cap keeps it clear of the
    // arena and the viewport edge.
    final heightFactor = (side / source.height).floor();
    final widthFactor = (layout.enemyMaxWidth / source.width).floor();
    final factor = math.max(1, math.min(heightFactor, widthFactor)).toDouble();
    final width = source.width * factor;
    final height = source.height * factor;
    final bob = (math.sin(elapsed * 1.6)).roundToDouble() * factor;
    final destination = Rect.fromLTWH(
      centre.dx - width / 2 + shake,
      centre.dy - height + bob,
      width,
      height,
    );
    canvas.drawImageRect(
      art.image,
      source,
      destination,
      Paint()
        ..filterQuality = FilterQuality.none
        ..color = const Color(
          0xFFFFFFFF,
        ).withValues(alpha: 1 - reaction * 0.35),
    );
  }

  /// Draws the Guardian at [anchor].
  void _paintGuardian(Canvas canvas, Offset anchor) {
    final scale = layout.protagonistScale;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(anchor.dx, anchor.dy - scale),
        width: 20 * scale,
        height: 5 * scale,
      ),
      _shadow,
    );

    final striking = guardianAttacking && guardianAttack != null;
    final visible = resolveVisibleBattleAnimation(
      idle: guardianIdle,
      attack: guardianAttack,
      attacking: guardianAttacking,
    );
    if (visible == null || visible.frames.isEmpty) {
      return;
    }

    final flash =
        guardianReaction.value > 0 &&
        (guardianReaction.value * 6).floor().isEven;
    // Idle frames are centred on the anchor; attack frames are right-anchored
    // so the wider strike art extends leftwards instead of over the
    // protagonist, while the Guardian stays fully on screen.
    final bodyAnchorX = striking ? 1.0 : 0.5;
    final frames = visible.frames;
    if (frames.isEmpty) {
      return;
    }
    final sprite =
        frames[_frameIndexAt(
              visible,
              striking
                  ? guardianAttackAnimation.value
                  : guardianIdleCycle.value,
            )]
            .sprite;
    final width = sprite.srcSize.x * scale;
    final height = sprite.srcSize.y * scale;
    final destination = Rect.fromLTWH(
      anchor.dx - width * bodyAnchorX,
      anchor.dy - height,
      width,
      height,
    );
    canvas.drawImageRect(
      sprite.image,
      Rect.fromLTWH(
        sprite.srcPosition.x,
        sprite.srcPosition.y,
        sprite.srcSize.x,
        sprite.srcSize.y,
      ),
      destination,
      flash ? _tint : (Paint()..filterQuality = FilterQuality.none),
    );
  }

  /// Draws the protagonist at [anchor].
  void _paintProtagonist(Canvas canvas, Offset anchor) {
    final scale = layout.protagonistScale;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(anchor.dx, anchor.dy - scale),
        width: 22 * scale,
        height: 6 * scale,
      ),
      _shadow,
    );

    final striking = attacking && attack != null;
    final visible = resolveVisibleBattleAnimation(
      idle: idle,
      attack: attack,
      attacking: attacking,
    );
    if (visible == null || visible.frames.isEmpty) {
      _paintPlaceholder(canvas, anchor);
      return;
    }

    final flash =
        playerReaction.value > 0 && (playerReaction.value * 6).floor().isEven;
    _paintAnimationFrame(
      canvas,
      visible,
      anchor,
      striking ? attackAnimation.value : idleCycle.value,
      striking ? _attackBodyAnchorX : _idleBodyAnchorX,
      paint: flash ? _tint : null,
    );
  }

  void _paintAnimationFrame(
    Canvas canvas,
    SpriteAnimation animation,
    Offset anchor,
    double progress,
    double bodyAnchorX, {
    Paint? paint,
  }) {
    final frames = animation.frames;
    if (frames.isEmpty) {
      return;
    }
    final sprite = frames[_frameIndexAt(animation, progress)].sprite;
    final scale = layout.protagonistScale;
    final width = sprite.srcSize.x * scale;
    final height = sprite.srcSize.y * scale;
    final destination = Rect.fromLTWH(
      anchor.dx - width * bodyAnchorX,
      anchor.dy - height,
      width,
      height,
    );
    canvas.drawImageRect(
      sprite.image,
      Rect.fromLTWH(
        sprite.srcPosition.x,
        sprite.srcPosition.y,
        sprite.srcSize.x,
        sprite.srcSize.y,
      ),
      destination,
      paint ?? (Paint()..filterQuality = FilterQuality.none),
    );
  }

  /// Frame shown at [progress] (0..1) of [animation]'s authored timeline.
  ///
  /// Follows each frame's own step time rather than splitting the clip evenly,
  /// so a strip with uneven durations plays at the speed it was drawn for.
  static int _frameIndexAt(SpriteAnimation animation, double progress) {
    final frames = animation.frames;
    if (frames.length <= 1) {
      return 0;
    }
    final total = frames.fold<double>(0, (sum, frame) => sum + frame.stepTime);
    if (total <= 0) {
      return (progress * frames.length).floor().clamp(0, frames.length - 1);
    }
    var remaining = progress.clamp(0.0, 1.0) * total;
    for (var i = 0; i < frames.length; i++) {
      if (remaining < frames[i].stepTime) {
        return i;
      }
      remaining -= frames[i].stepTime;
    }
    return frames.length - 1;
  }

  /// Fallback while protagonist art loads: a blocky silhouette in the same
  /// space, so the composition never shifts.
  void _paintPlaceholder(Canvas canvas, Offset anchor) {
    final scale = layout.protagonistScale;
    final rect = Rect.fromLTWH(
      anchor.dx - 6 * scale,
      anchor.dy - 12 * scale,
      12 * scale,
      12 * scale,
    );
    canvas.drawRect(rect, Paint()..color = const Color(0x332C5F9E));
    canvas.drawRect(
      Rect.fromLTWH(
        anchor.dx - 4 * scale,
        anchor.dy - 14 * scale,
        8 * scale,
        4 * scale,
      ),
      Paint()..color = const Color(0x552C5F9E),
    );
  }

  @override
  bool shouldRepaint(_CombatantsPainter oldDelegate) =>
      oldDelegate.layout != layout ||
      oldDelegate.enemy != enemy ||
      oldDelegate.idle != idle ||
      oldDelegate.attack != attack ||
      oldDelegate.attacking != attacking;
}

/// Shared translucent panel styling for the in-stage battle chrome.
///
/// It delegates to [gamePanelDecoration] so the battle panels use the same
/// two-pixel outline and square corners as every menu and dialogue box.
BoxDecoration battlePanelDecoration({Color? borderColor, double radius = 2}) {
  return gamePanelDecoration(
    borderColor: borderColor ?? AppColors.mist.withValues(alpha: 0.5),
    radius: radius,
    color: AppColors.voidBlack.withValues(alpha: 0.86),
  );
}
