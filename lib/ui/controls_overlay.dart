import 'dart:math' as math;

import 'package:flame/extensions.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../game/taegeuk_game.dart';

/// Pointer-isolated multi-touch controls styled with the Korean Taegeuk palette.
///
/// Uses raw [Listener] widgets exclusively (zero gesture-arena contention):
/// - The left ~48% area tracks one active [_stickPointerId], anchors a floating
///   joystick at touch-down, follows drag beyond `52dp`, and snaps its pivot on
///   deliberate pullback so 180° combat reversals flip `stick.x` instantaneously.
/// - Each right-side thumb-arc button isolates its own `int? _activePointerId`.
class ControlsOverlay extends StatefulWidget {
  const ControlsOverlay({super.key, required this.game, required this.hud});

  final TaegeukGame game;
  final HudSnapshot hud;

  @override
  State<ControlsOverlay> createState() => _ControlsOverlayState();
}

class _ControlsOverlayState extends State<ControlsOverlay>
    with SingleTickerProviderStateMixin {
  static const double _maxRadius = GameConstants.joystickMaxRadiusDp;
  static const double _deadzone = GameConstants.joystickDeadzone;
  static const double _reversalPullThreshold = 10.0;
  static const double _reversalDotThreshold = -0.65;

  // Floating joystick state (isolated to _stickPointerId).
  int? _stickPointerId;
  Offset _stickOrigin = Offset.zero;
  Offset _stickThumbOffset = Offset.zero;
  Offset? _recenterPivot;
  Offset _lastStickDir = Offset.zero;
  bool _hasDraggedPastMax = false;
  Vector2 _currentStick = Vector2.zero();

  // Independent pointer IDs for every right-hand action button.
  int? _kickPointerId;
  int? _dashPointerId;
  int? _specialPointerId;
  int? _kiPointerId;
  int? _furyPointerId;
  int? _interactPointerId;

  late final AnimationController _furyPulseController;

  @override
  void initState() {
    super.initState();
    _furyPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _syncFuryPulse();
  }

  @override
  void didUpdateWidget(covariant ControlsOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hud.furyGauge < 100.0 && _furyPointerId != null) {
      _furyPointerId = null;
    }
    if (widget.hud.interactPrompt == null && _interactPointerId != null) {
      _interactPointerId = null;
    }
    if ((oldWidget.hud.furyGauge >= 100.0) != (widget.hud.furyGauge >= 100.0)) {
      _syncFuryPulse();
    }
  }

  void _syncFuryPulse() {
    if (widget.hud.furyGauge >= 100.0) {
      if (!_furyPulseController.isAnimating) {
        _furyPulseController.repeat(reverse: true);
      }
    } else {
      _furyPulseController.stop();
      _furyPulseController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _furyPulseController.dispose();
    widget.game.setMoveVector(Vector2.zero());
    widget.game.setKickHeld(false);
    super.dispose();
  }

  void _handleStickDown(PointerDownEvent event, Size zoneSize) {
    if (!mounted || _stickPointerId != null) return;
    final clampedOrigin = _clampVisualAnchor(event.localPosition, zoneSize);
    setState(() {
      _stickPointerId = event.pointer;
      _stickOrigin = clampedOrigin;
      _stickThumbOffset = Offset.zero;
      _recenterPivot = null;
      _lastStickDir = Offset.zero;
      _hasDraggedPastMax = false;
      _currentStick = Vector2.zero();
    });
    widget.game.setMoveVector(Vector2.zero());
  }

  void _handleStickMove(PointerMoveEvent event, Size zoneSize) {
    if (!mounted || event.pointer != _stickPointerId) return;

    final pos = event.localPosition;

    // Velocity/peak-aware drag recentering: once the thumb pushes past the
    // 52dp rim, pulling back opposite the active direction re-anchors the
    // virtual origin at the peak rim position for instant 180° turnarounds.
    if (_hasDraggedPastMax &&
        _recenterPivot != null &&
        _lastStickDir != Offset.zero) {
      final pullBack = pos - _recenterPivot!;
      final pullDist = pullBack.distance;
      final alongStick =
          pullBack.dx * _lastStickDir.dx + pullBack.dy * _lastStickDir.dy;
      if (pullDist > 0.001 && alongStick < -_reversalPullThreshold) {
        final pullDirDot = alongStick / pullDist;
        if (pullDirDot < _reversalDotThreshold) {
          _stickOrigin = _recenterPivot!;
          _hasDraggedPastMax = false;
          _recenterPivot = null;
        }
      }
    }

    var delta = pos - _stickOrigin;
    var distance = delta.distance;

    if (distance > _maxRadius) {
      final dir = delta / distance;
      _stickOrigin = pos - dir * _maxRadius;
      _recenterPivot = pos;
      _hasDraggedPastMax = true;
      delta = dir * _maxRadius;
      distance = _maxRadius;
    } else if (_hasDraggedPastMax && distance >= _maxRadius - 2.0) {
      _recenterPivot = pos;
    }

    Vector2 nextVector;
    if (distance < _maxRadius * _deadzone) {
      nextVector = Vector2.zero();
    } else {
      final magnitude = (distance / _maxRadius).clamp(0.0, 1.0);
      final dir = delta / distance;
      _lastStickDir = dir;
      nextVector = Vector2(dir.dx * magnitude, dir.dy * magnitude);
    }

    setState(() {
      _stickThumbOffset = delta;
      _currentStick = nextVector;
    });
    widget.game.setMoveVector(nextVector);
  }

  void _handleStickUpOrCancel(PointerEvent event) {
    if (!mounted || event.pointer != _stickPointerId) return;
    setState(() {
      _stickPointerId = null;
      _stickThumbOffset = Offset.zero;
      _recenterPivot = null;
      _lastStickDir = Offset.zero;
      _hasDraggedPastMax = false;
      _currentStick = Vector2.zero();
    });
    widget.game.setMoveVector(Vector2.zero());
  }

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  Offset _clampVisualAnchor(Offset raw, Size zoneSize) {
    const pad = _maxRadius + 8.0;
    final maxX = math.max(pad, zoneSize.width - pad);
    final maxY = math.max(pad, zoneSize.height - pad);
    return Offset(raw.dx.clamp(pad, maxX), raw.dy.clamp(pad, maxY));
  }

  @override
  Widget build(BuildContext context) {
    final hud = widget.hud;
    final furyReady = hud.furyGauge >= 100.0;
    final specialRatio = hud.specialCooldownDuration > 0.0
        ? (hud.specialCooldown / hud.specialCooldownDuration).clamp(0.0, 1.0)
        : 0.0;

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final zoneSize = Size(
            constraints.maxWidth * 0.48,
            constraints.maxHeight,
          );
          final visualOrigin = _stickPointerId != null
              ? _clampVisualAnchor(_stickOrigin, zoneSize)
              : Offset.zero;

          return Stack(
            fit: StackFit.expand,
            children: [
              // Left ~48% floating joystick region (strictly single-pointer).
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: zoneSize.width,
                child: Listener(
                  key: const Key('controls_joystick_zone'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => _handleStickDown(e, zoneSize),
                  onPointerMove: (e) => _handleStickMove(e, zoneSize),
                  onPointerUp: _handleStickUpOrCancel,
                  onPointerCancel: _handleStickUpOrCancel,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_stickPointerId == null)
                        Positioned(
                          left: 26,
                          bottom: 26,
                          child: IgnorePointer(child: _IdleJoystickHint()),
                        ),
                      if (_stickPointerId != null)
                        IgnorePointer(
                          child: CustomPaint(
                            painter: _JoystickPainter(
                              origin: visualOrigin,
                              thumbOffset: _stickThumbOffset,
                              radius: _maxRadius,
                              activeMagnitude: _currentStick.length,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Right thumb-arc action buttons (each owns its own pointer ID).
              Positioned(
                right: 0,
                bottom: 0,
                width: 248,
                height: 244,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Contextual Interagir pill above the action arc.
                    if (hud.interactPrompt != null)
                      Positioned(
                        right: 16,
                        bottom: 188,
                        child: _IsolatedPointerTarget(
                          key: const Key('btn_interact'),
                          activePointerId: _interactPointerId,
                          onDown: (id) {
                            if (!mounted) return;
                            _safeSetState(() => _interactPointerId = id);
                            widget.game.pressInteract();
                          },
                          onRelease: () =>
                              _safeSetState(() => _interactPointerId = null),
                          child: _InteractPill(
                            label: hud.interactPrompt!,
                            pressed: _interactPointerId != null,
                          ),
                        ),
                      ),

                    // Fúria Taegeuk pulsing medallion (only at 100% gauge).
                    if (furyReady)
                      Positioned(
                        right: 176,
                        bottom: 66,
                        child: AnimatedBuilder(
                          animation: _furyPulseController,
                          builder: (context, child) {
                            final pulse = _furyPulseController.value;
                            return Transform.scale(
                              scale: 1.0 + pulse * 0.10,
                              child: child,
                            );
                          },
                          child: _IsolatedPointerTarget(
                            key: const Key('btn_fury'),
                            activePointerId: _furyPointerId,
                            onDown: (id) {
                              if (!mounted) return;
                              _safeSetState(() => _furyPointerId = id);
                              widget.game.pressFury();
                            },
                            onRelease: () =>
                                _safeSetState(() => _furyPointerId = null),
                            child: _RoundActionButton(
                              size: 56,
                              label: 'FÚRIA',
                              icon: Icons.whatshot_rounded,
                              fillColor: GameConstants.taegeukCrimson,
                              borderColor: GameConstants.imperialGold,
                              glowColor: GameConstants.imperialGold,
                              pressed: _furyPointerId != null,
                            ),
                          ),
                        ),
                      ),

                    // Ki (jade charge dots + recharge ring).
                    Positioned(
                      right: 22,
                      bottom: 116,
                      child: _IsolatedPointerTarget(
                        key: const Key('btn_ki'),
                        activePointerId: _kiPointerId,
                        onDown: (id) {
                          if (!mounted) return;
                          _safeSetState(() => _kiPointerId = id);
                          widget.game.pressKi();
                        },
                        onRelease: () =>
                            _safeSetState(() => _kiPointerId = null),
                        child: _RoundActionButton(
                          size: 56,
                          label: 'KI',
                          icon: Icons.blur_circular_rounded,
                          fillColor: const Color(0xCC102B26),
                          borderColor: hud.kiCharges > 0
                              ? const Color(0xFF3FD6B0)
                              : GameConstants.dancheongJade.withValues(
                                  alpha: 0.45,
                                ),
                          glowColor: hud.kiCharges > 0
                              ? GameConstants.dancheongJade
                              : null,
                          pressed: _kiPointerId != null,
                          dimmed: hud.kiCharges <= 0,
                          cooldownRatio: hud.kiCharges < hud.maxKiCharges
                              ? (1.0 - hud.kiRechargeProgress).clamp(0.0, 1.0)
                              : 0.0,
                          chargeCount: hud.kiCharges,
                          maxChargeCount: hud.maxKiCharges,
                          pipColor: const Color(0xFF4BE0B8),
                        ),
                      ),
                    ),

                    // Especial (radial cooldown sweep + seconds text).
                    Positioned(
                      right: 98,
                      bottom: 92,
                      child: _IsolatedPointerTarget(
                        key: const Key('btn_special'),
                        activePointerId: _specialPointerId,
                        onDown: (id) {
                          if (!mounted) return;
                          _safeSetState(() => _specialPointerId = id);
                          widget.game.pressSpecial();
                        },
                        onRelease: () =>
                            _safeSetState(() => _specialPointerId = null),
                        child: _RoundActionButton(
                          size: 60,
                          label: hud.specialCooldown > 0.05
                              ? hud.specialCooldown.toStringAsFixed(1)
                              : 'ESP',
                          icon: hud.specialCooldown > 0.05
                              ? null
                              : Icons.cyclone_rounded,
                          fillColor: const Color(0xCC282012),
                          borderColor: specialRatio > 0.0
                              ? GameConstants.imperialGold.withValues(
                                  alpha: 0.45,
                                )
                              : GameConstants.imperialGold,
                          glowColor: specialRatio == 0.0
                              ? GameConstants.imperialGold
                              : null,
                          pressed: _specialPointerId != null,
                          dimmed: specialRatio > 0.0,
                          cooldownRatio: specialRatio,
                        ),
                      ),
                    ),

                    // Dash / Naaga (royal blue + crisp #4C96FF highlight rim + charge pips).
                    Positioned(
                      right: 108,
                      bottom: 14,
                      child: _IsolatedPointerTarget(
                        key: const Key('btn_dash'),
                        activePointerId: _dashPointerId,
                        onDown: (id) {
                          if (!mounted) return;
                          _safeSetState(() => _dashPointerId = id);
                          widget.game.pressDash();
                        },
                        onRelease: () =>
                            _safeSetState(() => _dashPointerId = null),
                        child: _RoundActionButton(
                          size: 60,
                          label: 'DASH',
                          icon: Icons.double_arrow_rounded,
                          fillColor: const Color(0xCC0D2347),
                          borderColor: hud.dashCharges > 0
                              ? const Color(0xFF4C96FF)
                              : GameConstants.royalBlue.withValues(alpha: 0.55),
                          glowColor: hud.dashCharges > 0
                              ? const Color(0xFF4C96FF)
                              : null,
                          pressed: _dashPointerId != null,
                          dimmed: hud.dashCharges <= 0,
                          cooldownRatio: hud.dashCharges < hud.maxDashCharges
                              ? (1.0 - hud.dashRechargeProgress).clamp(0.0, 1.0)
                              : 0.0,
                          chargeCount: hud.dashCharges,
                          maxChargeCount: hud.maxDashCharges,
                          pipColor: const Color(0xFF6BAEFF),
                        ),
                      ),
                    ),

                    // Chute (large primary button with hold-to-chain).
                    Positioned(
                      right: 16,
                      bottom: 16,
                      child: _IsolatedPointerTarget(
                        key: const Key('btn_kick'),
                        activePointerId: _kickPointerId,
                        onDown: (id) {
                          if (!mounted) return;
                          _safeSetState(() => _kickPointerId = id);
                          widget.game.pressKick();
                          widget.game.setKickHeld(true);
                        },
                        onRelease: () {
                          if (!mounted) return;
                          _safeSetState(() => _kickPointerId = null);
                          widget.game.setKickHeld(false);
                        },
                        child: _RoundActionButton(
                          size: 82,
                          label: hud.isCounterReady ? 'CONTRA!' : 'CHUTE',
                          icon: Icons.sports_martial_arts_rounded,
                          fillColor: hud.isCounterReady
                              ? const Color(0xE6E04832)
                              : const Color(0xE0CD2E3A),
                          borderColor: GameConstants.imperialGold,
                          glowColor: hud.isCounterReady
                              ? GameConstants.imperialGold
                              : GameConstants.taegeukCrimson,
                          pressed: _kickPointerId != null,
                          isPrimary: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _IsolatedPointerTarget extends StatelessWidget {
  const _IsolatedPointerTarget({
    super.key,
    required this.activePointerId,
    required this.onDown,
    required this.onRelease,
    required this.child,
  });

  final int? activePointerId;
  final ValueChanged<int> onDown;
  final VoidCallback onRelease;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (activePointerId != null) return;
        onDown(event.pointer);
      },
      onPointerUp: (event) {
        if (event.pointer == activePointerId) {
          onRelease();
        }
      },
      onPointerCancel: (event) {
        if (event.pointer == activePointerId) {
          onRelease();
        }
      },
      child: child,
    );
  }
}

class _RoundActionButton extends StatelessWidget {
  const _RoundActionButton({
    required this.size,
    required this.label,
    required this.fillColor,
    required this.borderColor,
    this.icon,
    this.glowColor,
    this.pressed = false,
    this.dimmed = false,
    this.isPrimary = false,
    this.cooldownRatio = 0.0,
    this.chargeCount,
    this.maxChargeCount,
    this.pipColor = GameConstants.imperialGold,
  });

  final double size;
  final String label;
  final IconData? icon;
  final Color fillColor;
  final Color borderColor;
  final Color? glowColor;
  final bool pressed;
  final bool dimmed;
  final bool isPrimary;
  final double cooldownRatio;
  final int? chargeCount;
  final int? maxChargeCount;
  final Color pipColor;

  @override
  Widget build(BuildContext context) {
    final scale = pressed ? 0.91 : 1.0;

    return AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 55),
      child: SizedBox(
        width: size,
        height: size + (maxChargeCount != null && maxChargeCount! > 0 ? 12 : 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: pressed
                    ? Color.lerp(fillColor, GameConstants.imperialGold, 0.25)
                    : fillColor,
                border: Border.all(
                  color: borderColor,
                  width: isPrimary ? 3.0 : 2.2,
                ),
                boxShadow: [
                  if (glowColor != null && !dimmed)
                    BoxShadow(
                      color: glowColor!.withValues(
                        alpha: pressed ? 0.65 : 0.35,
                      ),
                      blurRadius: isPrimary ? 14 : 9,
                      spreadRadius: pressed ? 1.5 : 0.5,
                    ),
                ],
              ),
              child: CustomPaint(
                painter: cooldownRatio > 0.0
                    ? _RadialCooldownPainter(
                        ratio: cooldownRatio,
                        ringOnly:
                            (chargeCount ?? 0) > 0 &&
                            (maxChargeCount ?? 0) > 0 &&
                            (chargeCount ?? 0) < (maxChargeCount ?? 0),
                      )
                    : null,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null)
                        Icon(
                          icon,
                          size: isPrimary ? 28 : 20,
                          color: dimmed
                              ? GameConstants.dobokWhite.withValues(alpha: 0.45)
                              : GameConstants.dobokWhite,
                        ),
                      Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          color: dimmed
                              ? GameConstants.dobokWhite.withValues(alpha: 0.65)
                              : GameConstants.dobokWhite,
                          fontSize: icon == null
                              ? 14
                              : (isPrimary ? 10.5 : 9.0),
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (maxChargeCount != null && maxChargeCount! > 0) ...[
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(maxChargeCount!, (i) {
                  final filled = i < (chargeCount ?? 0);
                  return Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled ? pipColor : GameConstants.uiLacquer,
                      border: Border.all(
                        color: filled
                            ? GameConstants.dobokWhite
                            : pipColor.withValues(alpha: 0.45),
                        width: 1.1,
                      ),
                    ),
                  );
                }),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InteractPill extends StatelessWidget {
  const _InteractPill({required this.label, required this.pressed});

  final String label;
  final bool pressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: pressed ? 0.94 : 1.0,
      duration: const Duration(milliseconds: 55),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40, maxWidth: 196),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: GameConstants.uiLacquer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: GameConstants.imperialGold, width: 2.0),
            boxShadow: [
              BoxShadow(
                color: GameConstants.imperialGold.withValues(alpha: 0.35),
                blurRadius: 10,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.touch_app_rounded,
                size: 16,
                color: GameConstants.imperialGold,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: GameConstants.dobokWhite,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IdleJoystickHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.34,
      child: Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: GameConstants.uiLacquer,
          border: Border.all(
            color: GameConstants.dobokWhite.withValues(alpha: 0.6),
            width: 2.0,
          ),
        ),
        child: Center(
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: GameConstants.imperialGold, width: 1.8),
            ),
          ),
        ),
      ),
    );
  }
}

class _JoystickPainter extends CustomPainter {
  const _JoystickPainter({
    required this.origin,
    required this.thumbOffset,
    required this.radius,
    required this.activeMagnitude,
  });

  final Offset origin;
  final Offset thumbOffset;
  final double radius;
  final double activeMagnitude;

  @override
  void paint(Canvas canvas, Size size) {
    final outerBg = Paint()..color = const Color(0x88141824);
    final outerStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = GameConstants.dobokWhite.withValues(alpha: 0.55);

    canvas.drawCircle(origin, radius, outerBg);
    canvas.drawCircle(origin, radius, outerStroke);

    // Subtle directional crosshairs matching cardinal Taekwondo step axes.
    final axisPaint = Paint()
      ..strokeWidth = 1.0
      ..color = GameConstants.imperialGold.withValues(alpha: 0.25);
    canvas.drawLine(
      Offset(origin.dx - radius * 0.72, origin.dy),
      Offset(origin.dx + radius * 0.72, origin.dy),
      axisPaint,
    );
    canvas.drawLine(
      Offset(origin.dx, origin.dy - radius * 0.72),
      Offset(origin.dx, origin.dy + radius * 0.72),
      axisPaint,
    );

    final thumbCenter = origin + thumbOffset;
    final knobColor = activeMagnitude > 0.75
        ? GameConstants.taegeukCrimson
        : GameConstants.royalBlue;
    canvas.drawCircle(
      thumbCenter,
      20,
      Paint()..color = knobColor.withValues(alpha: 0.85),
    );
    canvas.drawCircle(
      thumbCenter,
      20,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = GameConstants.imperialGold,
    );
  }

  @override
  bool shouldRepaint(covariant _JoystickPainter oldDelegate) {
    return oldDelegate.origin != origin ||
        oldDelegate.thumbOffset != thumbOffset ||
        oldDelegate.activeMagnitude != activeMagnitude;
  }
}

class _RadialCooldownPainter extends CustomPainter {
  const _RadialCooldownPainter({required this.ratio, this.ringOnly = false});

  final double ratio;

  /// Partially charged multi-charge buttons paint only the recharge ring.
  final bool ringOnly;

  @override
  void paint(Canvas canvas, Size size) {
    final clamped = ratio.clamp(0.0, 1.0);
    if (clamped <= 0.0) return;

    final rect = Offset.zero & size;
    final sweepPaint = Paint()
      ..color = const Color(0xAA0A0D16)
      ..style = PaintingStyle.fill;
    if (!ringOnly) {
      canvas.drawArc(
        rect.deflate(2.0),
        -math.pi / 2,
        math.pi * 2 * clamped,
        true,
        sweepPaint,
      );
    }

    final ringPaint = Paint()
      ..color = GameConstants.imperialGold.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    canvas.drawArc(
      rect.deflate(2.5),
      -math.pi / 2,
      math.pi * 2 * (1.0 - clamped),
      false,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RadialCooldownPainter oldDelegate) {
    return oldDelegate.ratio != ratio || oldDelegate.ringOnly != ringOnly;
  }
}
