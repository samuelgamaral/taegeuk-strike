import 'dart:math';

import 'package:flame/extensions.dart';

import '../core/constants.dart';
import '../models/belt_and_meta.dart';
import '../models/boon.dart';
import '../models/hero_build.dart';
import 'arena_geometry.dart';

/// Current locomotion or combat action state for the Taekwondo fighter.
enum FighterAction {
  idle,
  move,
  dash,
  kick1,
  kick2,
  kick3,
  dashKick,
  special,
  kiCast,
  fury,
  hurt,
}

/// High-priority inputs retained for [GameConstants.inputBufferDuration] so
/// taps pressed slightly before recovery finishes execute on the first legal frame.
enum BufferedAction { kick, special, ki, dash, fury }

/// Per-frame touch/keyboard input snapshot fed into [MovementController.update].
class MovementInput {
  MovementInput({
    Vector2? stick,
    this.kickHeld = false,
    this.kickPressed = false,
    this.dashPressed = false,
    this.specialPressed = false,
    this.kiPressed = false,
    this.furyPressed = false,
  }) : stick = stick ?? Vector2.zero();

  factory MovementInput.idle() => MovementInput();

  final Vector2 stick;
  final bool kickHeld;
  final bool kickPressed;
  final bool dashPressed;
  final bool specialPressed;
  final bool kiPressed;
  final bool furyPressed;
}

/// Combat arc payload emitted when a kick, special, dash-kick, or fury fires.
class AttackSwingEvent {
  AttackSwingEvent({
    required this.action,
    required this.origin,
    required this.direction,
    required this.range,
    this.minRangeExclusive = 0.0,
    required this.arcRadians,
    required this.damageScale,
    required this.knockback,
    required this.breaksGuard,
    required this.isDashKick,
    required this.isCounterEmpowered,
  });

  final FighterAction action;
  final Vector2 origin;
  final Vector2 direction;
  final double range;
  final double minRangeExclusive;
  final double arcRadians;
  final double damageScale;
  final double knockback;
  final bool breaksGuard;
  final bool isDashKick;
  final bool isCounterEmpowered;
}

/// Projectile spawn payload emitted when casting *Kihap* (Onda de Ki).
class KiCastEvent {
  KiCastEvent({required this.origin, required this.direction});

  final Vector2 origin;
  final Vector2 direction;
}

/// Translucent dash afterimage positioned along the fighter's eased dash path.
class DashGhost {
  DashGhost({
    required this.position,
    required this.facing,
    this.age = 0.0,
    required this.golden,
  });

  final Vector2 position;
  final Vector2 facing;
  double age;
  final bool golden;
}

/// Per-step output emitted by [MovementController.update].
class MovementStepResult {
  const MovementStepResult({
    this.attackSwing,
    this.secondaryWindSwing,
    this.kiCast,
    this.triggeredFury = false,
    this.startedDash = false,
    this.emittedTurnDust = false,
    required this.moveResolution,
  });

  final AttackSwingEvent? attackSwing;
  final AttackSwingEvent? secondaryWindSwing;
  final KiCastEvent? kiCast;
  final bool triggeredFury;
  final bool startedDash;
  final bool emittedTurnDust;
  final MoveResolution moveResolution;
}

class _ActionSpec {
  const _ActionSpec({
    required this.duration,
    required this.dashCancelAt,
    required this.lungeDistance,
    required this.lungeDuration,
    required this.range,
    required this.arcRadians,
    required this.damageScale,
    required this.knockback,
    required this.breaksGuard,
  });

  final double duration;
  final double dashCancelAt;
  final double lungeDistance;
  final double lungeDuration;
  final double range;
  final double arcRadians;
  final double damageScale;
  final double knockback;
  final bool breaksGuard;
}

/// Pure-Dart Taekwondo movement, dash, buffering, aim-assist, and action state
/// machine tuned for responsive Android touchscreen combat feel.
class MovementController {
  MovementController({
    Vector2? initialPosition,
    Vector2? initialFacing,
    this.radius = defaultPlayerRadius,
    MetaProgress? meta,
    List<EquippedBoon> boons = const [],
    HeroBuildStats? buildStats,
    double initialFury = 0.0,
  }) : _position = initialPosition?.clone() ?? Vector2.zero(),
       _facing = _normalizeOrDefault(initialFacing, Vector2(1.0, 0.0)),
       _meta = meta ?? MetaProgress.initial(),
       _boons = List.unmodifiable(boons),
       _explicitBuildStats = buildStats,
       _resolvedBuildStats = ConstellationStatsResolver.resolve(
         meta ?? MetaProgress.initial(),
       ),
       _furyGauge = initialFury.isFinite ? initialFury.clamp(0.0, 100.0) : 0.0 {
    _dashCharges = maxDashCharges;
    _kiCharges = maxKiCharges;
  }

  static const double defaultPlayerRadius = 10.0;
  static const double dashGhostLifetime = 0.30;
  static const double _comboWindowDuration = 0.35;
  static const double _turnDustCooldownDuration = 0.18;
  static const double _turnDustDotThreshold = -0.5; // cos(120 deg)
  static const double _softAimBlend = 0.85;
  static const double _maxFury = 100.0;

  static const _kick1Spec = _ActionSpec(
    duration: 0.20,
    dashCancelAt: 0.07,
    lungeDistance: 11.0,
    lungeDuration: 0.08,
    range: 40.0,
    arcRadians: 85.0 * pi / 180.0,
    damageScale: 1.0,
    knockback: 115.0,
    breaksGuard: false,
  );

  static const _kick2Spec = _ActionSpec(
    duration: 0.24,
    dashCancelAt: 0.09,
    lungeDistance: 14.0,
    lungeDuration: 0.09,
    range: 44.0,
    arcRadians: 130.0 * pi / 180.0,
    damageScale: 1.2,
    knockback: 155.0,
    breaksGuard: false,
  );

  static const _kick3Spec = _ActionSpec(
    duration: 0.32,
    dashCancelAt: 0.12,
    lungeDistance: 18.0,
    lungeDuration: 0.11,
    range: 48.0,
    arcRadians: 150.0 * pi / 180.0,
    damageScale: 1.6,
    knockback: 290.0,
    breaksGuard: false,
  );

  static const _dashKickSpec = _ActionSpec(
    duration: 0.26,
    dashCancelAt: 0.10,
    lungeDistance: 28.0,
    lungeDuration: 0.11,
    range: 54.0,
    arcRadians: 95.0 * pi / 180.0,
    damageScale: GameConstants.dashKickDamageScale,
    knockback: 210.0,
    breaksGuard: false,
  );

  static const _specialSpec = _ActionSpec(
    duration: 0.36,
    dashCancelAt: 0.15,
    lungeDistance: 10.0,
    lungeDuration: 0.12,
    range: 56.0,
    arcRadians: 2.0 * pi,
    damageScale: 1.8,
    knockback: 260.0,
    breaksGuard: true,
  );

  static const _furySpec = _ActionSpec(
    duration: 0.55,
    dashCancelAt: 0.45,
    lungeDistance: 0.0,
    lungeDuration: 0.0,
    range: 84.0,
    arcRadians: 2.0 * pi,
    damageScale: 3.0,
    knockback: 320.0,
    breaksGuard: true,
  );

  static const double _kiCastDuration = 0.18;
  static const double _kiCastDashCancelAt = 0.08;

  final double radius;
  MetaProgress _meta;
  List<EquippedBoon> _boons;
  HeroBuildStats? _explicitBuildStats;
  HeroBuildStats _resolvedBuildStats;

  Vector2 _position;
  Vector2 _velocity = Vector2.zero();
  Vector2 _facing;
  Vector2 _dashDir = Vector2(1.0, 0.0);
  Vector2 _lungeDir = Vector2(1.0, 0.0);

  FighterAction _action = FighterAction.idle;
  double _actionTimer = 0.0;
  double _hurtDuration = 0.0;
  int _comboStep = 0;
  double _comboResetTimer = 0.0;

  int _dashCharges = 1;
  double _dashRechargeTimer = 0.0;
  double _dashIFrameGraceTimer = 0.0;
  double _dashKickWindowTimer = 0.0;
  bool _perfectDodgeTriggeredThisDash = false;
  int _ghostsEmittedThisDash = 0;

  int _kiCharges = 2;
  double _kiRechargeTimer = 0.0;

  double _specialCooldown = 0.0;
  double _furyGauge;

  double _hitstopTimer = 0.0;
  double _slowMoTimer = 0.0;
  double _counterWindowTimer = 0.0;
  double _hurtIFrameTimer = 0.0;
  double _turnDustCooldown = 0.0;

  BufferedAction? _bufferedAction;
  double _inputBufferTimer = 0.0;

  final List<DashGhost> _ghosts = [];

  bool get _hasVentoCeleste => _boons.any((b) => b.id == BoonId.ventoCeleste);

  HeroBuildStats get buildStats => _explicitBuildStats ?? _resolvedBuildStats;

  // ConstellationStatsResolver already folds meta.beltRank.moveSpeedBonus in.
  double get moveSpeed =>
      GameConstants.playerMoveSpeed *
      buildStats.moveSpeedMultiplier *
      (_hasVentoCeleste ? 1.15 : 1.0);

  double get dashRechargeDuration =>
      GameConstants.dashRechargeTime * buildStats.dashCooldownMultiplier;

  double get kiRechargeDuration =>
      GameConstants.kiRechargeTime * buildStats.kiCooldownMultiplier;

  double _effectiveDuration(FighterAction action, _ActionSpec? spec) {
    final base = spec?.duration ?? _kiCastDuration;
    if (_isKickAction(action)) {
      return base / buildStats.attackCadenceMultiplier;
    }
    return base;
  }

  double _effectiveDashCancelAt(FighterAction action, _ActionSpec? spec) {
    final base = spec?.dashCancelAt ?? _kiCastDashCancelAt;
    if (_isKickAction(action)) {
      return base / buildStats.attackCadenceMultiplier;
    }
    return base;
  }

  double _effectiveLungeDuration(FighterAction action, _ActionSpec spec) {
    if (_isKickAction(action)) {
      return spec.lungeDuration / buildStats.attackCadenceMultiplier;
    }
    return spec.lungeDuration;
  }

  Vector2 get position => _position.clone();
  Vector2 get velocity => _velocity.clone();
  Vector2 get facing => _facing.clone();
  FighterAction get action => _action;
  double get actionTimer => _actionTimer;
  int get comboStep => _comboStep;

  int get dashCharges => _dashCharges;
  int get maxDashCharges =>
      (buildStats.baseDashCharges + (_hasVentoCeleste ? 1 : 0))
          .clamp(1, GameConstants.maxDashChargesCap);

  double get dashRechargeProgress => _dashCharges >= maxDashCharges
      ? 0.0
      : (_dashRechargeTimer / dashRechargeDuration).clamp(0.0, 1.0);

  int get kiCharges => _kiCharges;
  int get maxKiCharges => buildStats.maxKiCharges.clamp(
    GameConstants.kiBaseCharges,
    GameConstants.maxKiChargesCap,
  );

  double get kiRechargeProgress => _kiCharges >= maxKiCharges
      ? 0.0
      : (_kiRechargeTimer / kiRechargeDuration).clamp(0.0, 1.0);

  double get specialCooldown => _specialCooldown;
  double get furyGauge => _furyGauge;

  bool get isInvulnerable =>
      _action == FighterAction.dash ||
      _action == FighterAction.fury ||
      _dashIFrameGraceTimer > 0.0 ||
      _hurtIFrameTimer > 0.0;

  bool get isPerfectDodgeCounterReady => _counterWindowTimer > 0.0;
  double get hitstopTimer => _hitstopTimer;
  double get slowMoTimer => _slowMoTimer;

  double get effectiveTimeScale =>
      _slowMoTimer > 0.0 ? GameConstants.perfectDodgeTimeScale : 1.0;

  List<DashGhost> get ghosts => List.unmodifiable(_ghosts);

  /// Updates permanent Constellation/Belt modifiers and equipped Boons mid-run
  /// without exceeding hard resource caps.
  void applyLoadout({
    MetaProgress? meta,
    List<EquippedBoon>? boons,
    HeroBuildStats? buildStats,
  }) {
    final prevMaxDash = maxDashCharges;
    final prevMaxKi = maxKiCharges;

    if (meta != null) {
      _meta = meta;
      _resolvedBuildStats = ConstellationStatsResolver.resolve(_meta);
    }
    if (buildStats != null) {
      _explicitBuildStats = buildStats;
    }
    if (boons != null) _boons = List.unmodifiable(boons);

    final nextMaxDash = maxDashCharges;
    if (nextMaxDash > prevMaxDash) {
      _dashCharges = min(
        nextMaxDash,
        _dashCharges + (nextMaxDash - prevMaxDash),
      );
    } else {
      _dashCharges = _dashCharges.clamp(0, nextMaxDash);
    }
    if (_dashCharges >= nextMaxDash) _dashRechargeTimer = 0.0;

    final nextMaxKi = maxKiCharges;
    if (nextMaxKi > prevMaxKi) {
      _kiCharges = min(nextMaxKi, _kiCharges + (nextMaxKi - prevMaxKi));
    } else {
      _kiCharges = _kiCharges.clamp(0, nextMaxKi);
    }
    if (_kiCharges >= nextMaxKi) _kiRechargeTimer = 0.0;
  }

  /// Adds Fury scaled by build mastery (already includes belt bonus), clamped `0..100`.
  void addFury(double amount) {
    if (!amount.isFinite || amount <= 0.0) return;
    _furyGauge = (_furyGauge + amount * buildStats.furyGainMultiplier).clamp(
      0.0,
      _maxFury,
    );
  }

  /// Freezes movement and action progression briefly for impact juice.
  void triggerHitstop(double duration) {
    if (!duration.isFinite || duration <= 0.0) return;
    _hitstopTimer = max(_hitstopTimer, duration);
  }

  /// Applies brief knockback stagger and post-hit invulnerability frames.
  void triggerHurt({
    Vector2? knockbackVelocity,
    double duration = 0.20,
    double iFrameDuration = 0.45,
  }) {
    _action = FighterAction.hurt;
    _actionTimer = 0.0;
    _hurtDuration = max(0.0, duration);
    _hurtIFrameTimer = max(_hurtIFrameTimer, iFrameDuration);
    _comboStep = 0;
    _comboResetTimer = 0.0;
    _dashKickWindowTimer = 0.0;
    _velocity = knockbackVelocity?.clone() ?? Vector2.zero();
  }

  /// Resets transient combat state when entering a fresh room or Dojang hub.
  void resetForRoom(Vector2 spawnPosition, {double? furyGauge}) {
    _position = spawnPosition.clone();
    _velocity = Vector2.zero();
    _action = FighterAction.idle;
    _actionTimer = 0.0;
    _comboStep = 0;
    _comboResetTimer = 0.0;
    _dashCharges = maxDashCharges;
    _dashRechargeTimer = 0.0;
    _dashIFrameGraceTimer = 0.0;
    _dashKickWindowTimer = 0.0;
    _perfectDodgeTriggeredThisDash = false;
    _ghostsEmittedThisDash = 0;
    _kiCharges = maxKiCharges;
    _kiRechargeTimer = 0.0;
    _specialCooldown = 0.0;
    _hitstopTimer = 0.0;
    _slowMoTimer = 0.0;
    _counterWindowTimer = 0.0;
    _hurtIFrameTimer = 0.0;
    _turnDustCooldown = 0.0;
    _bufferedAction = null;
    _inputBufferTimer = 0.0;
    _ghosts.clear();
    if (furyGauge != null && furyGauge.isFinite) {
      _furyGauge = furyGauge.clamp(0.0, _maxFury);
    }
  }

  /// Evaluates *Pihagi* (Perfect Dodge) against an enemy attack or projectile.
  ///
  /// Debounced once per dash so grazing the same hitbox across consecutive
  /// frames never awards duplicate Fury or slow-mo.
  bool checkPerfectDodge(Vector2 threatCenter, double threatRadius) {
    final inDashIFrames =
        _action == FighterAction.dash || _dashIFrameGraceTimer > 0.0;
    if (!inDashIFrames || _perfectDodgeTriggeredThisDash) {
      return false;
    }

    final safeThreatRadius = max(0.0, threatRadius);
    final combined = radius + safeThreatRadius;
    if (_position.distanceToSquared(threatCenter) > combined * combined) {
      return false;
    }

    _perfectDodgeTriggeredThisDash = true;
    _slowMoTimer = GameConstants.perfectDodgeSlowMoDuration;
    _counterWindowTimer = GameConstants.counterWindowDuration;
    addFury(GameConstants.perfectDodgeFuryGain);
    return true;
  }

  /// Advances movement, action states, buffering, dash ghosts, and wall-sliding
  /// physics by `rawDt` (clamped to [GameConstants.maxDt]).
  MovementStepResult update(
    double rawDt,
    MovementInput input,
    ArenaBounds arena, {
    List<Vector2> nearbyEnemyPositions = const [],
  }) {
    final clampedDt = rawDt.isFinite
        ? rawDt.clamp(0.0, GameConstants.maxDt)
        : 0.0;

    // Capture fresh button presses even during hitstop so taps are never lost.
    final capturedBufferThisFrame = _captureInputBuffer(input);

    if (_hitstopTimer > 0.0) {
      _hitstopTimer = max(0.0, _hitstopTimer - clampedDt);
      return MovementStepResult(
        moveResolution: MoveResolution(
          position: _position.clone(),
          hitWall: false,
          wallNormal: Vector2.zero(),
        ),
      );
    }

    // Use active slow-mo scale before ticking down the real-time timer.
    final simDt = clampedDt * effectiveTimeScale;
    _slowMoTimer = max(0.0, _slowMoTimer - clampedDt);
    _counterWindowTimer = max(0.0, _counterWindowTimer - clampedDt);
    _hurtIFrameTimer = max(0.0, _hurtIFrameTimer - clampedDt);
    _turnDustCooldown = max(0.0, _turnDustCooldown - clampedDt);

    if (!capturedBufferThisFrame && _inputBufferTimer > 0.0) {
      _inputBufferTimer = max(0.0, _inputBufferTimer - clampedDt);
      if (_inputBufferTimer == 0.0) {
        _bufferedAction = null;
      }
    }

    _ageGhosts(clampedDt);
    _tickCooldowns(simDt);

    final effectiveStick = _applyDeadzone(input.stick);
    AttackSwingEvent? emittedSwing;
    AttackSwingEvent? emittedSecondaryWindSwing;
    KiCastEvent? emittedKi;
    var triggeredFury = false;
    var startedDash = false;
    var emittedTurnDust = false;

    void applyOutcome(_ActionOutcome outcome) {
      if (outcome.swing != null) emittedSwing = outcome.swing;
      if (outcome.secondaryWindSwing != null) {
        emittedSecondaryWindSwing = outcome.secondaryWindSwing;
      }
      if (outcome.kiCast != null) emittedKi = outcome.kiCast;
      if (outcome.triggeredFury) triggeredFury = true;
      if (outcome.startedDash) startedDash = true;
    }

    // Check immediate cancels or fresh triggers before stepping motion so
    // taps feel 0-frame responsive.
    final preOutcome = _tryStartAction(
      input: input,
      effectiveStick: effectiveStick,
      nearbyEnemyPositions: nearbyEnemyPositions,
    );
    if (preOutcome != null) {
      applyOutcome(preOutcome);
    }

    var delta = Vector2.zero();
    var moveResolution = MoveResolution(
      position: _position.clone(),
      hitWall: false,
      wallNormal: Vector2.zero(),
    );

    if (_action == FighterAction.dash) {
      final dashDist =
          GameConstants.dashDistance * buildStats.dashDistanceMultiplier;
      final prevTime = _actionTimer;
      final nextTime = prevTime + simDt;
      final u0 = (prevTime / GameConstants.dashDuration).clamp(0.0, 1.0);
      final u1 = (nextTime / GameConstants.dashDuration).clamp(0.0, 1.0);

      final eased0 = _easeOutQuad(u0);
      final eased1 = _easeOutQuad(u1);
      final stepDistance = dashDist * (eased1 - eased0);
      delta = _dashDir * stepDistance;

      final startPos = _position.clone();
      moveResolution = ArenaGeometry.resolveCircleMove(
        from: _position,
        delta: delta,
        radius: radius,
        bounds: arena,
      );
      _position = moveResolution.position.clone();

      _velocity = simDt > 0.0
          ? (_position - startPos) / simDt
          : _dashDir *
                (dashDist * 2.0 * (1.0 - u1) / GameConstants.dashDuration);

      // Emit exactly 4 evenly-spaced afterimages across the dash regardless of
      // frame rate by interpolating along the eased displacement fraction.
      final easedSpan = eased1 - eased0;
      while (_ghostsEmittedThisDash < GameConstants.dashGhostCount) {
        final targetU = _ghostsEmittedThisDash / GameConstants.dashGhostCount;
        if (u1 + 1e-6 < targetU) break;
        final frac = easedSpan > 1e-6
            ? ((_easeOutQuad(targetU) - eased0) / easedSpan).clamp(0.0, 1.0)
            : 0.0;
        final ghostPos = startPos + (_position - startPos) * frac;
        _ghosts.add(
          DashGhost(
            position: ghostPos,
            facing: _dashDir.clone(),
            golden: _meta.beltRank.hasGoldenDashAura,
          ),
        );
        _ghostsEmittedThisDash++;
      }

      _actionTimer = nextTime;
      if (_actionTimer >= GameConstants.dashDuration - 1e-9) {
        _action = _velocity.length2 > 1e-2
            ? FighterAction.move
            : FighterAction.idle;
        _actionTimer = 0.0;
        _dashIFrameGraceTimer = buildStats.perfectDodgeGraceDuration;
        _dashKickWindowTimer = GameConstants.dashKickWindow;

        final postDashOutcome = _tryStartAction(
          input: input,
          effectiveStick: effectiveStick,
          nearbyEnemyPositions: nearbyEnemyPositions,
        );
        if (postDashOutcome != null) {
          applyOutcome(postDashOutcome);
        }
      }
    } else if (_isAttackOrCast(_action)) {
      final spec = _specFor(_action);
      final duration = _effectiveDuration(_action, spec);
      final prevTime = _actionTimer;
      final nextTime = prevTime + simDt;

      if (spec != null &&
          spec.lungeDistance > 0.0 &&
          spec.lungeDuration > 0.0) {
        final lungeDur = _effectiveLungeDuration(_action, spec);
        final u0 = (prevTime / lungeDur).clamp(0.0, 1.0);
        final u1 = (nextTime / lungeDur).clamp(0.0, 1.0);
        final stepDist =
            spec.lungeDistance * (_easeOutQuad(u1) - _easeOutQuad(u0));
        delta = _lungeDir * stepDist;
      }

      final startPos = _position.clone();
      moveResolution = ArenaGeometry.resolveCircleMove(
        from: _position,
        delta: delta,
        radius: radius,
        bounds: arena,
      );
      _position = moveResolution.position.clone();
      _velocity = simDt > 0.0 ? (_position - startPos) / simDt : Vector2.zero();

      _actionTimer = nextTime;
      if (_actionTimer >= duration - 1e-9) {
        final finished = _action;
        _action = FighterAction.idle;
        _actionTimer = 0.0;

        if (finished == FighterAction.kick1) {
          _comboStep = 1;
          _comboResetTimer = _comboWindowDuration;
        } else if (finished == FighterAction.kick2) {
          _comboStep = 2;
          _comboResetTimer = _comboWindowDuration;
        } else if (finished == FighterAction.dashKick) {
          _comboStep = 1;
          _comboResetTimer = _comboWindowDuration;
        } else {
          _comboStep = 0;
          _comboResetTimer = 0.0;
        }

        final followUp = _tryStartAction(
          input: input,
          effectiveStick: effectiveStick,
          nearbyEnemyPositions: nearbyEnemyPositions,
        );
        if (followUp != null) {
          applyOutcome(followUp);
        }
      } else {
        // Also fire buffered dash/fury cancels on the exact frame recovery opens.
        final cancelOutcome = _tryStartAction(
          input: input,
          effectiveStick: effectiveStick,
          nearbyEnemyPositions: nearbyEnemyPositions,
        );
        if (cancelOutcome != null) {
          applyOutcome(cancelOutcome);
        }
      }
    } else if (_action == FighterAction.hurt) {
      delta = _velocity * simDt;
      moveResolution = ArenaGeometry.resolveCircleMove(
        from: _position,
        delta: delta,
        radius: radius,
        bounds: arena,
      );
      _position = moveResolution.position.clone();

      // Dampen hurt knockback quickly.
      final decel = (moveSpeed / GameConstants.playerDecelTime) * simDt;
      _velocity = _moveToward(_velocity, Vector2.zero(), decel);

      _actionTimer += simDt;
      if (_actionTimer >= _hurtDuration - 1e-9) {
        _action = FighterAction.idle;
        _actionTimer = 0.0;
      }
    } else {
      // Free locomotion (idle / move) with crisp accel, decel, and turn-dust.
      final speed = moveSpeed;
      final hasStick = effectiveStick.length2 > 1e-6;

      if (hasStick &&
          _turnDustCooldown <= 0.0 &&
          _velocity.length >= speed * 0.45) {
        final prevDir = _velocity.normalized();
        final nextDir = effectiveStick.normalized();
        if (prevDir.dot(nextDir) < _turnDustDotThreshold) {
          emittedTurnDust = true;
          _turnDustCooldown = _turnDustCooldownDuration;
        }
      }

      final targetVel = effectiveStick * speed;
      final rateTime = hasStick
          ? GameConstants.playerAccelTime
          : GameConstants.playerDecelTime;
      final maxDelta = (speed / rateTime) * simDt;
      _velocity = _moveToward(_velocity, targetVel, maxDelta);

      if (hasStick) {
        _facing = effectiveStick.normalized();
      }

      delta = _velocity * simDt;
      moveResolution = ArenaGeometry.resolveCircleMove(
        from: _position,
        delta: delta,
        radius: radius,
        bounds: arena,
      );
      _position = moveResolution.position.clone();

      _action = (_velocity.length2 > 1e-2 || hasStick)
          ? FighterAction.move
          : FighterAction.idle;
    }

    return MovementStepResult(
      attackSwing: emittedSwing,
      secondaryWindSwing: emittedSecondaryWindSwing,
      kiCast: emittedKi,
      triggeredFury: triggeredFury,
      startedDash: startedDash,
      emittedTurnDust: emittedTurnDust,
      moveResolution: moveResolution,
    );
  }

  bool _captureInputBuffer(MovementInput input) {
    if (input.furyPressed && _canBufferAction(BufferedAction.fury)) {
      _setBuffer(BufferedAction.fury);
      return true;
    }
    if (input.dashPressed && _canBufferAction(BufferedAction.dash)) {
      _setBuffer(BufferedAction.dash);
      return true;
    }
    if (input.specialPressed && _canBufferAction(BufferedAction.special)) {
      _setBuffer(BufferedAction.special);
      return true;
    }
    if (input.kiPressed && _canBufferAction(BufferedAction.ki)) {
      _setBuffer(BufferedAction.ki);
      return true;
    }
    if (input.kickPressed) {
      _setBuffer(BufferedAction.kick);
      return true;
    }
    return false;
  }

  void _setBuffer(BufferedAction action) {
    _bufferedAction = action;
    _inputBufferTimer = GameConstants.inputBufferDuration;
  }

  bool _canBufferAction(BufferedAction action) => switch (action) {
    BufferedAction.fury => _furyGauge >= _maxFury,
    BufferedAction.dash =>
      _dashCharges > 0 ||
          (maxDashCharges > 0 &&
              (dashRechargeDuration - _dashRechargeTimer) <=
                  GameConstants.inputBufferDuration),
    BufferedAction.special =>
      _specialCooldown <= GameConstants.inputBufferDuration,
    BufferedAction.ki =>
      _kiCharges > 0 ||
          (maxKiCharges > 0 &&
              (kiRechargeDuration - _kiRechargeTimer) <=
                  GameConstants.inputBufferDuration),
    BufferedAction.kick => true,
  };

  void _consumeBuffer() {
    _bufferedAction = null;
    _inputBufferTimer = 0.0;
  }

  void _ageGhosts(double clampedDt) {
    for (var i = _ghosts.length - 1; i >= 0; i--) {
      _ghosts[i].age += clampedDt;
      if (_ghosts[i].age >= dashGhostLifetime) {
        _ghosts.removeAt(i);
      }
    }
  }

  void _tickCooldowns(double simDt) {
    _dashIFrameGraceTimer = max(0.0, _dashIFrameGraceTimer - simDt);
    _dashKickWindowTimer = max(0.0, _dashKickWindowTimer - simDt);
    _specialCooldown = max(0.0, _specialCooldown - simDt);

    if (_comboResetTimer > 0.0) {
      _comboResetTimer = max(0.0, _comboResetTimer - simDt);
      if (_comboResetTimer == 0.0 && !_isKickAction(_action)) {
        _comboStep = 0;
      }
    }

    if (_dashCharges < maxDashCharges) {
      final dashRecharge = dashRechargeDuration;
      _dashRechargeTimer += simDt;
      while (_dashCharges < maxDashCharges &&
          _dashRechargeTimer >= dashRecharge) {
        _dashRechargeTimer -= dashRecharge;
        _dashCharges++;
      }
      if (_dashCharges >= maxDashCharges) {
        _dashRechargeTimer = 0.0;
      }
    } else {
      _dashRechargeTimer = 0.0;
    }

    if (_kiCharges < maxKiCharges) {
      final recharge = kiRechargeDuration;
      _kiRechargeTimer += simDt;
      while (_kiCharges < maxKiCharges && _kiRechargeTimer >= recharge) {
        _kiRechargeTimer -= recharge;
        _kiCharges++;
      }
      if (_kiCharges >= maxKiCharges) {
        _kiRechargeTimer = 0.0;
      }
    } else {
      _kiRechargeTimer = 0.0;
    }
  }

  _ActionOutcome? _tryStartAction({
    required MovementInput input,
    required Vector2 effectiveStick,
    required List<Vector2> nearbyEnemyPositions,
  }) {
    if (_action == FighterAction.hurt) return null;

    final candidate =
        _bufferedAction ??
        (input.kickHeld && _isFreeState ? BufferedAction.kick : null);
    if (candidate == null) return null;

    final canDashCancel = _canDashCancelNow();

    switch (candidate) {
      case BufferedAction.fury:
        if (_furyGauge >= _maxFury && (_isFreeState || canDashCancel)) {
          _consumeBuffer();
          return _startFury();
        }
        return null;

      case BufferedAction.dash:
        if (_dashCharges > 0 && (_isFreeState || canDashCancel)) {
          _consumeBuffer();
          return _startDash(effectiveStick);
        }
        return null;

      case BufferedAction.special:
        if (_specialCooldown <= 0.0 && _isFreeState) {
          _consumeBuffer();
          return _startAttack(
            action: FighterAction.special,
            effectiveStick: effectiveStick,
            nearbyEnemyPositions: nearbyEnemyPositions,
            isDashKick: false,
          );
        }
        return null;

      case BufferedAction.ki:
        if (_kiCharges > 0 && _isFreeState) {
          _consumeBuffer();
          return _startKiCast(effectiveStick, nearbyEnemyPositions);
        }
        return null;

      case BufferedAction.kick:
        final inSecondHalfOfDash =
            _action == FighterAction.dash &&
            _actionTimer >= GameConstants.dashDuration * 0.5;
        if (inSecondHalfOfDash ||
            (_isFreeState && _dashKickWindowTimer > 0.0)) {
          _consumeBuffer();
          _dashKickWindowTimer = 0.0;
          return _startAttack(
            action: FighterAction.dashKick,
            effectiveStick: effectiveStick,
            nearbyEnemyPositions: nearbyEnemyPositions,
            isDashKick: true,
          );
        }
        if (_isFreeState) {
          _consumeBuffer();
          final nextKick = switch (_comboStep) {
            1 => FighterAction.kick2,
            2 => FighterAction.kick3,
            _ => FighterAction.kick1,
          };
          return _startAttack(
            action: nextKick,
            effectiveStick: effectiveStick,
            nearbyEnemyPositions: nearbyEnemyPositions,
            isDashKick: false,
          );
        }
        return null;
    }
  }

  bool get _isFreeState =>
      _action == FighterAction.idle || _action == FighterAction.move;

  bool _canDashCancelNow() {
    if (_isFreeState) return true;
    if (_action == FighterAction.kiCast) {
      return _actionTimer >= _kiCastDashCancelAt;
    }
    final spec = _specFor(_action);
    if (spec == null) return false;
    return _actionTimer >= _effectiveDashCancelAt(_action, spec);
  }

  _ActionOutcome _startDash(Vector2 effectiveStick) {
    _dashCharges--;
    _dashDir = effectiveStick.length2 > 1e-6
        ? effectiveStick.normalized()
        : _facing.normalized();
    _facing = _dashDir.clone();
    _action = FighterAction.dash;
    _actionTimer = 0.0;
    _comboStep = 0;
    _comboResetTimer = 0.0;
    _dashKickWindowTimer = 0.0;
    _perfectDodgeTriggeredThisDash = false;
    _ghostsEmittedThisDash = 0;
    return const _ActionOutcome(startedDash: true);
  }

  _ActionOutcome _startAttack({
    required FighterAction action,
    required Vector2 effectiveStick,
    required List<Vector2> nearbyEnemyPositions,
    required bool isDashKick,
  }) {
    final spec = _specFor(action)!;
    final aimDir = _resolveAimDirection(effectiveStick, nearbyEnemyPositions);
    _facing = aimDir.clone();
    _lungeDir = aimDir.clone();
    _action = action;
    _actionTimer = 0.0;
    _comboResetTimer = 0.0;

    if (action == FighterAction.special) {
      _specialCooldown =
          GameConstants.specialCooldown * buildStats.specialCooldownMultiplier;
    }

    var damageScale = spec.damageScale;
    var isCounterEmpowered = false;
    if (_isKickAction(action) && _counterWindowTimer > 0.0) {
      isCounterEmpowered = true;
      damageScale *=
          1.0 +
          GameConstants.counterDamageBonus +
          buildStats.counterDamageBonusExtra;
      _counterWindowTimer = 0.0;
    }

    final range = action == FighterAction.special
        ? spec.range * buildStats.specialRadiusMultiplier
        : (_isKickAction(action)
              ? spec.range *
                    buildStats.meleeRangeMultiplier *
                    (action == FighterAction.kick3
                        ? buildStats.kick3RangeBonusMultiplier
                        : 1.0)
              : spec.range);
    final arcRadians = spec.arcRadians >= 2.0 * pi - 1e-4
        ? spec.arcRadians
        : min(2.0 * pi, spec.arcRadians + buildStats.meleeArcBonusRadians);
    final knockback =
        (_isKickAction(action) || action == FighterAction.special)
        ? spec.knockback * buildStats.knockbackMultiplier
        : spec.knockback;
    final breaksGuard =
        spec.breaksGuard ||
        (action == FighterAction.kick3 && buildStats.hasGuardBreakKick3);

    AttackSwingEvent? secondaryWindSwing;
    if (action == FighterAction.kick3 && buildStats.hasWindGustKick3) {
      secondaryWindSwing = AttackSwingEvent(
        action: FighterAction.kick3,
        origin: _position.clone(),
        direction: aimDir,
        range: range + 14.0,
        minRangeExclusive: range,
        arcRadians: 60.0 * pi / 180.0,
        damageScale: damageScale * 0.40,
        knockback: knockback * 0.40,
        breaksGuard: false,
        isDashKick: false,
        isCounterEmpowered: isCounterEmpowered,
      );
    }

    return _ActionOutcome(
      swing: AttackSwingEvent(
        action: action,
        origin: _position.clone(),
        direction: aimDir,
        range: range,
        arcRadians: arcRadians,
        damageScale: damageScale,
        knockback: knockback,
        breaksGuard: breaksGuard,
        isDashKick: isDashKick,
        isCounterEmpowered: isCounterEmpowered,
      ),
      secondaryWindSwing: secondaryWindSwing,
    );
  }

  _ActionOutcome _startKiCast(
    Vector2 effectiveStick,
    List<Vector2> nearbyEnemyPositions,
  ) {
    _kiCharges--;
    final aimDir = _resolveAimDirection(effectiveStick, nearbyEnemyPositions);
    _facing = aimDir.clone();
    _lungeDir = aimDir.clone();
    _action = FighterAction.kiCast;
    _actionTimer = 0.0;
    _comboResetTimer = 0.0;
    return _ActionOutcome(
      kiCast: KiCastEvent(
        origin: _position + aimDir * (radius + 4.0),
        direction: aimDir,
      ),
    );
  }

  _ActionOutcome _startFury() {
    _furyGauge = 0.0;
    _action = FighterAction.fury;
    _actionTimer = 0.0;
    _comboStep = 0;
    _comboResetTimer = 0.0;
    _dashKickWindowTimer = 0.0;
    return _ActionOutcome(
      triggeredFury: true,
      swing: AttackSwingEvent(
        action: FighterAction.fury,
        origin: _position.clone(),
        direction: _facing.clone(),
        range: _furySpec.range,
        arcRadians: _furySpec.arcRadians,
        damageScale: _furySpec.damageScale,
        knockback: _furySpec.knockback,
        breaksGuard: _furySpec.breaksGuard,
        isDashKick: false,
        isCounterEmpowered: false,
      ),
    );
  }

  Vector2 _resolveAimDirection(
    Vector2 effectiveStick,
    List<Vector2> nearbyEnemyPositions,
  ) {
    final baseDir = effectiveStick.length2 > 1e-6
        ? effectiveStick.normalized()
        : _facing.normalized();

    if (nearbyEnemyPositions.isEmpty) return baseDir;

    final maxHalfAngle = GameConstants.softAimHalfAngleDegrees * pi / 180.0;
    const maxRange = GameConstants.softAimRange;
    const maxRangeSq = maxRange * maxRange;

    Vector2? bestEnemyDir;
    var bestDistSq = double.infinity;
    var bestAngle = double.infinity;

    for (final enemyPos in nearbyEnemyPositions) {
      final toEnemy = enemyPos - _position;
      final distSq = toEnemy.length2;
      if (distSq <= 1e-4 || distSq > maxRangeSq) continue;

      final enemyDir = toEnemy / sqrt(distSq);
      final dot = baseDir.dot(enemyDir).clamp(-1.0, 1.0);
      final angle = acos(dot);
      if (angle > maxHalfAngle) continue;

      if (distSq < bestDistSq - 1e-4 ||
          ((distSq - bestDistSq).abs() <= 1e-4 && angle < bestAngle)) {
        bestDistSq = distSq;
        bestAngle = angle;
        bestEnemyDir = enemyDir;
      }
    }

    if (bestEnemyDir == null) return baseDir;

    // Gently rotate along the unit circle toward the locked target while never
    // overriding an explicit stick pointing away from it (> +/-35 deg).
    final baseAngle = atan2(baseDir.y, baseDir.x);
    final targetAngle = atan2(bestEnemyDir.y, bestEnemyDir.x);
    final diff = atan2(
      sin(targetAngle - baseAngle),
      cos(targetAngle - baseAngle),
    );
    final nudgedAngle = baseAngle + diff * _softAimBlend;
    return Vector2(cos(nudgedAngle), sin(nudgedAngle));
  }

  static Vector2 _applyDeadzone(Vector2 rawStick) {
    final mag = rawStick.length;
    if (!mag.isFinite || mag < GameConstants.joystickDeadzone) {
      return Vector2.zero();
    }
    final clamped = min(1.0, mag);
    final scaled =
        (clamped - GameConstants.joystickDeadzone) /
        (1.0 - GameConstants.joystickDeadzone);
    return (rawStick / mag) * scaled;
  }

  static Vector2 _moveToward(Vector2 current, Vector2 target, double maxDelta) {
    final diff = target - current;
    final dist = diff.length;
    if (dist <= maxDelta || dist <= 1e-9) {
      return target.clone();
    }
    return current + (diff / dist) * maxDelta;
  }

  static double _easeOutQuad(double t) {
    final inv = 1.0 - t;
    return 1.0 - inv * inv;
  }

  static Vector2 _normalizeOrDefault(Vector2? vector, Vector2 fallback) {
    if (vector == null || vector.length2 <= 1e-8) return fallback;
    return vector.normalized();
  }

  static bool _isAttackOrCast(FighterAction action) =>
      _specFor(action) != null || action == FighterAction.kiCast;

  static bool _isKickAction(FighterAction action) =>
      action == FighterAction.kick1 ||
      action == FighterAction.kick2 ||
      action == FighterAction.kick3 ||
      action == FighterAction.dashKick;

  static _ActionSpec? _specFor(FighterAction action) => switch (action) {
    FighterAction.kick1 => _kick1Spec,
    FighterAction.kick2 => _kick2Spec,
    FighterAction.kick3 => _kick3Spec,
    FighterAction.dashKick => _dashKickSpec,
    FighterAction.special => _specialSpec,
    FighterAction.fury => _furySpec,
    _ => null,
  };
}

class _ActionOutcome {
  const _ActionOutcome({
    this.swing,
    this.secondaryWindSwing,
    this.kiCast,
    this.triggeredFury = false,
    this.startedDash = false,
  });

  final AttackSwingEvent? swing;
  final AttackSwingEvent? secondaryWindSwing;
  final KiCastEvent? kiCast;
  final bool triggeredFury;
  final bool startedDash;
}
