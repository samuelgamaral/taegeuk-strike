import 'dart:math';

import 'package:flame/extensions.dart';

import '../core/constants.dart';
import '../models/boon.dart';
import 'arena_geometry.dart';
import 'combat_engine.dart';

/// Archetypes for all regular enemies, the Mini-Boss, the 2-phase Final Boss,
/// Baekho's Phase 2 clones, and the interactive Dojang training dummy.
enum EnemyType {
  recrutaSombrio(
    displayName: 'Recruta Sombrio',
    baseMaxHp: 45,
    radius: 11.0,
    moveSpeed: 72.0,
    baseDamage: 12,
  ),
  arqueiroEspiritual(
    displayName: 'Arqueiro Espiritual',
    baseMaxHp: 36,
    radius: 10.5,
    moveSpeed: 64.0,
    baseDamage: 10,
  ),
  mongeEscudo(
    displayName: 'Monge de Escudo',
    baseMaxHp: 78,
    radius: 13.5,
    moveSpeed: 48.0,
    baseDamage: 16,
  ),
  assassinoBambu(
    displayName: 'Assassino do Bambu',
    baseMaxHp: 42,
    radius: 10.0,
    moveSpeed: 108.0,
    baseDamage: 14,
  ),
  guardaRealLanca(
    displayName: 'Guarda Real de Lança',
    baseMaxHp: 260,
    radius: 16.0,
    moveSpeed: 68.0,
    baseDamage: 18,
    isBossType: true,
  ),
  graoMestreBaekho(
    displayName: 'Grão-Mestre Baekho',
    baseMaxHp: 520,
    radius: 18.0,
    moveSpeed: 82.0,
    baseDamage: 22,
    isBossType: true,
  ),
  baekhoClone(
    displayName: 'Clone Sombrio',
    baseMaxHp: 65,
    radius: 13.0,
    moveSpeed: 96.0,
    baseDamage: 12,
  ),
  bonecoTreino(
    displayName: 'Boneco de Treino',
    baseMaxHp: 9999,
    radius: 13.0,
    moveSpeed: 0.0,
    baseDamage: 8,
    isDummyType: true,
  );

  const EnemyType({
    required this.displayName,
    required this.baseMaxHp,
    required this.radius,
    required this.moveSpeed,
    required this.baseDamage,
    this.isBossType = false,
    this.isDummyType = false,
  });

  final String displayName;
  final int baseMaxHp;
  final double radius;
  final double moveSpeed;
  final int baseDamage;
  final bool isBossType;
  final bool isDummyType;
}

/// Finite-state machine phases for every enemy, boss, and training dummy.
enum EnemyAIState { idle, chase, telegraph, attack, recover, dead }

/// Visual telegraph shapes rendered before an enemy attack executes.
enum TelegraphShape { flash, laserLine, circleAoe, coneSweep, crossWave }

/// Active attack pattern selected when entering [EnemyAIState.telegraph].
enum EnemyAttackPattern {
  lunge,
  spiritArrow,
  shieldBash,
  blinkDash,
  spearThrust,
  coneSweep,
  martialDash,
  crescentKick,
  axeShockwave,
  crossWave,
  dummySwing,
}

/// Read-only visual payload describing an active enemy wind-up warning.
class EnemyTelegraph {
  EnemyTelegraph({
    required this.shape,
    required Vector2 origin,
    required Vector2 target,
    required this.radius,
    required this.progress,
    this.arcRadians = 0.0,
    this.color = GameConstants.taegeukCrimson,
  }) : origin = origin.clone(),
       target = target.clone();

  final TelegraphShape shape;
  final Vector2 origin;
  final Vector2 target;
  final double radius;
  final double progress;
  final double arcRadians;
  final Color color;
}

/// Spawn payload for an enemy ranged projectile (arrows, crescent waves,
/// Trigram cross-waves).
class EnemyProjectileSpec {
  EnemyProjectileSpec({
    required Vector2 origin,
    required Vector2 velocity,
    required this.radius,
    required this.damage,
    required this.color,
  }) : origin = origin.clone(),
       velocity = velocity.clone();

  final Vector2 origin;
  final Vector2 velocity;
  final double radius;
  final int damage;
  final Color color;
}

/// Active melee threat hitbox emitted during an enemy's attack frames for
/// player damage and *Pihagi* (Perfect Dodge) detection.
class EnemyThreatHitbox {
  EnemyThreatHitbox({
    required this.sourceEnemyId,
    required this.shape,
    required Vector2 origin,
    required Vector2 direction,
    required this.range,
    required this.arcRadians,
    required this.damage,
  }) : origin = origin.clone(),
       direction = direction.length2 > 1e-8
           ? direction.normalized()
           : Vector2(1.0, 0.0);

  final String sourceEnemyId;
  final TelegraphShape shape;
  final Vector2 origin;
  final Vector2 direction;
  final double range;
  final double arcRadians;
  final int damage;

  /// Returns whether a circular actor at [center] with [targetRadius] overlaps
  /// this threat volume.
  bool containsCircle(Vector2 center, double targetRadius) {
    final toTarget = center - origin;
    final reach = range + max(0.0, targetRadius);
    final distSq = toTarget.length2;
    if (distSq > reach * reach) return false;
    if (arcRadians >= 2.0 * pi - 1e-4 || distSq <= 1e-8) return true;

    final targetDir = toTarget / sqrt(distSq);
    final dot = direction.dot(targetDir).clamp(-1.0, 1.0);
    return acos(dot) <= arcRadians * 0.5 + 1e-6;
  }
}

/// Per-frame output returned by [EnemyAIController.updateEnemy].
class EnemyStepOutput {
  const EnemyStepOutput({
    this.meleeHitbox,
    this.projectiles = const [],
    this.summonedEnemies = const [],
    this.triggeredPhase2 = false,
  });

  final EnemyThreatHitbox? meleeHitbox;
  final List<EnemyProjectileSpec> projectiles;
  final List<EnemyInstance> summonedEnemies;
  final bool triggeredPhase2;
}

/// Mutable runtime state for a single enemy, boss, clone, or training dummy.
class EnemyInstance extends CombatTarget {
  EnemyInstance({
    required super.id,
    required this.type,
    required super.position,
    super.velocity,
    super.radius,
    required super.hp,
    super.maxHp,
    super.facing,
    super.hasFrontalShield,
    super.shieldBrokenTimer,
    super.status,
    super.isBoss,
    super.isDummy,
    this.aiState = EnemyAIState.idle,
    this.bossPhase = 1,
    this.summonedReinforcements = false,
    this.activeTelegraph,
    this.hitFlashTimer = 0.0,
    this.stateTimer = 0.0,
    this.stateDuration = 0.0,
    this.attackCooldown = 0.25,
    this.patternIndex = 0,
    this.attackFired = false,
    this.isSummon = false,
    this.isElite = false,
    this.activePattern = EnemyAttackPattern.lunge,
    Vector2? attackOrigin,
    Vector2? attackTarget,
    Vector2? attackDirection,
  }) : attackOrigin = attackOrigin?.clone() ?? position.clone(),
       attackTarget = attackTarget?.clone() ?? position.clone(),
       attackDirection =
           attackDirection != null && attackDirection.length2 > 1e-8
           ? attackDirection.normalized()
           : Vector2(-1.0, 0.0);

  /// Creates an [EnemyInstance] populated with balanced archetype stats.
  factory EnemyInstance.create({
    required String id,
    required EnemyType type,
    required Vector2 position,
    double hpScale = 1.0,
    int? maxHpOverride,
    bool isSummon = false,
    bool isElite = false,
    double initialCooldown = 0.25,
  }) {
    final scaledHp =
        maxHpOverride ?? max(1, (type.baseMaxHp * hpScale).round());
    return EnemyInstance(
      id: id,
      type: type,
      position: position,
      radius: type.radius,
      hp: scaledHp,
      maxHp: scaledHp,
      hasFrontalShield: type == EnemyType.mongeEscudo,
      isBoss: type.isBossType,
      isDummy: type.isDummyType,
      aiState: type.isDummyType ? EnemyAIState.idle : EnemyAIState.chase,
      attackCooldown: type.isDummyType ? 1.8 : initialCooldown,
      isSummon: isSummon,
      isElite: isElite,
      activePattern: _defaultPatternFor(type),
    );
  }

  final EnemyType type;
  EnemyAIState aiState;
  int bossPhase;
  bool summonedReinforcements;
  EnemyTelegraph? activeTelegraph;
  double hitFlashTimer;
  double stateTimer;
  double stateDuration;
  double attackCooldown;
  int patternIndex;
  bool attackFired;
  bool isSummon;
  final bool isElite;
  EnemyAttackPattern activePattern;
  Vector2 attackOrigin;
  Vector2 attackTarget;
  Vector2 attackDirection;

  /// True while `assassinoBambu` shimmers before executing its blink-dash.
  bool get isShimmering =>
      type == EnemyType.assassinoBambu && aiState == EnemyAIState.telegraph;

  bool get isDead => !isDummy && hp <= 0;

  static EnemyAttackPattern _defaultPatternFor(EnemyType type) =>
      switch (type) {
        EnemyType.recrutaSombrio => EnemyAttackPattern.lunge,
        EnemyType.arqueiroEspiritual => EnemyAttackPattern.spiritArrow,
        EnemyType.mongeEscudo => EnemyAttackPattern.shieldBash,
        EnemyType.assassinoBambu => EnemyAttackPattern.blinkDash,
        EnemyType.guardaRealLanca => EnemyAttackPattern.spearThrust,
        EnemyType.graoMestreBaekho => EnemyAttackPattern.martialDash,
        EnemyType.baekhoClone => EnemyAttackPattern.lunge,
        EnemyType.bonecoTreino => EnemyAttackPattern.dummySwing,
      };
}

/// Pure-Dart AI state-machine controller for all enemies, bosses, and the
/// Dojang dummy, featuring unmistakable telegraphs, status-effect pauses,
/// boss phase escalations, soft separation, and strict arena clamping.
class EnemyAIController {
  // Exact spec telegraph durations (seconds).
  static const double recrutaSombrioTelegraph = 0.40;
  static const double arqueiroEspiritualTelegraph = 0.65;
  static const double mongeEscudoTelegraph = 0.55;
  static const double assassinoBambuTelegraph = 0.38;
  static const double guardaRealSpearTelegraph = 0.50;
  static const double guardaRealSweepTelegraph = 0.55;
  static const double baekhoDashTelegraph = 0.45;
  static const double baekhoCrescentTelegraph = 0.48;
  static const double baekhoShockwaveTelegraph = 0.65;
  static const double baekhoCrossWaveTelegraph = 0.55;
  static const double baekhoCloneTelegraph = 0.42;
  static const double bonecoTreinoTelegraph = 0.85;

  static const double _mongeTurnRateRadPerSec = 1.65;
  static final double _mongeBashMinDot = cos(pi * 0.85 * 0.5);
  static const double _separationPadding = 4.0;
  static const double _phase2CadenceScale = 0.80;
  static const double _phase2RecoveryScale = 0.65;

  static const double _arrowSpeed = 260.0;
  static const double _crescentSpeed = 225.0;
  static const double _crossWaveSpeed = 210.0;

  static const double _bonecoIdleDuration = 1.8;
  static const double _bonecoAttackDuration = 0.22;
  static const double _bonecoRecoverDuration = 0.60;

  int _summonCounter = 0;

  /// Advances [enemy] by [dt] (clamped to [GameConstants.maxDt]), returning
  /// any active melee hitbox, newly spawned projectiles, summoned enemies, and
  /// boss Phase 2 transition signal.
  EnemyStepOutput updateEnemy(
    EnemyInstance enemy,
    double dt,
    Vector2 playerPos,
    ArenaBounds arena,
  ) {
    if (!dt.isFinite || dt <= 0.0) {
      return const EnemyStepOutput();
    }

    final clampedDt = min(dt, GameConstants.maxDt);
    enemy.hitFlashTimer = max(0.0, enemy.hitFlashTimer - clampedDt);

    // Training dummy can never die.
    if (enemy.isDummy) {
      if (enemy.hp <= 0) enemy.hp = 1;
    } else if (enemy.hp <= 0) {
      enemy.aiState = EnemyAIState.dead;
      enemy.activeTelegraph = null;
      enemy.velocity = Vector2.zero();
      return const EnemyStepOutput();
    }

    // Check boss HP-threshold triggers before stun/freeze early return so
    // burst damage while crowd-controlled never drops summons or Phase 2.
    final summoned = <EnemyInstance>[];
    var triggeredPhase2 = false;
    if (enemy.type == EnemyType.guardaRealLanca &&
        !enemy.summonedReinforcements &&
        enemy.hp <= enemy.maxHp * 0.5) {
      enemy.summonedReinforcements = true;
      summoned.addAll(_spawnMiniBossReinforcements(enemy, playerPos, arena));
    } else if (enemy.type == EnemyType.graoMestreBaekho &&
        enemy.bossPhase == 1 &&
        enemy.hp <= enemy.maxHp * 0.5) {
      enemy.bossPhase = 2;
      triggeredPhase2 = true;
      if (!enemy.summonedReinforcements) {
        enemy.summonedReinforcements = true;
        summoned.addAll(_spawnBaekhoClones(enemy, playerPos, arena));
      }
      // Immediately cue the signature 4-way Trigram cross-wave on Phase 2.
      enemy.patternIndex = 3;
      enemy.activeTelegraph = null;
      enemy.attackFired = false;
      enemy.stateTimer = 0.0;
      enemy.stateDuration = 0.0;
      enemy.attackCooldown = 0.0;
      enemy.aiState = EnemyAIState.chase;
    }

    // Respect Freeze/Stun (speedMultiplier == 0.0) and Chill (0.7).
    final speedMult = enemy.status.speedMultiplier;
    if (speedMult <= 0.0) {
      enemy.velocity = Vector2.zero();
      return EnemyStepOutput(
        summonedEnemies: summoned,
        triggeredPhase2: triggeredPhase2,
      );
    }
    final effectiveDt = clampedDt * speedMult;

    if (enemy.isDummy) {
      final hitbox = _updateDummy(enemy, effectiveDt, playerPos);
      return EnemyStepOutput(meleeHitbox: hitbox);
    }

    final toPlayer = playerPos - enemy.position;
    final distToPlayer = toPlayer.length;
    final dirToPlayer = distToPlayer > 1e-6
        ? toPlayer / distToPlayer
        : enemy.facing.clone();

    EnemyThreatHitbox? meleeHitbox;
    final projectiles = <EnemyProjectileSpec>[];

    switch (enemy.aiState) {
      case EnemyAIState.dead:
        break;
      case EnemyAIState.idle:
        enemy.aiState = EnemyAIState.chase;
        _updateChase(
          enemy,
          effectiveDt,
          playerPos,
          dirToPlayer,
          distToPlayer,
          arena,
        );
      case EnemyAIState.chase:
        _updateChase(
          enemy,
          effectiveDt,
          playerPos,
          dirToPlayer,
          distToPlayer,
          arena,
        );
      case EnemyAIState.telegraph:
        _updateTelegraph(
          enemy,
          effectiveDt,
          arena,
          onAttackTick: (hit, spawnedProj) {
            meleeHitbox = hit;
            projectiles.addAll(spawnedProj);
          },
        );
      case EnemyAIState.attack:
        final res = _updateAttack(enemy, effectiveDt, arena);
        meleeHitbox = res.hitbox;
        projectiles.addAll(res.projectiles);
      case EnemyAIState.recover:
        _updateRecover(enemy, effectiveDt);
    }

    // Keep mongeEscudo rotating slowly toward the player outside its own telegraph.
    if (enemy.type == EnemyType.mongeEscudo &&
        enemy.aiState != EnemyAIState.telegraph &&
        enemy.aiState != EnemyAIState.attack) {
      enemy.facing = _rotateToward(
        enemy.facing,
        dirToPlayer,
        _mongeTurnRateRadPerSec * effectiveDt,
      );
    }

    return EnemyStepOutput(
      meleeHitbox: meleeHitbox,
      projectiles: projectiles,
      summonedEnemies: summoned,
      triggeredPhase2: triggeredPhase2,
    );
  }

  /// Applies gentle pairwise repulsion between nearby living non-dummy enemies
  /// so packs never stack onto a single pixel, resolving every displacement
  /// through [ArenaGeometry.resolveCircleMove].
  static bool _isCommitted(EnemyInstance e) =>
      e.aiState == EnemyAIState.telegraph || e.aiState == EnemyAIState.attack;

  static void applySeparation(
    List<EnemyInstance> enemies,
    ArenaBounds arena,
    double dt, {
    double strength = 95.0,
  }) {
    if (!dt.isFinite || dt <= 0.0 || enemies.length < 2) return;
    final clampedDt = min(dt, GameConstants.maxDt);
    final deltas = List<Vector2>.generate(
      enemies.length,
      (_) => Vector2.zero(),
      growable: false,
    );

    for (var i = 0; i < enemies.length; i++) {
      final a = enemies[i];
      if (a.isDead || a.isDummy || _isCommitted(a)) continue;
      for (var j = i + 1; j < enemies.length; j++) {
        final b = enemies[j];
        if (b.isDead || b.isDummy || _isCommitted(b)) continue;

        final minDist = a.radius + b.radius + _separationPadding;
        final diff = a.position - b.position;
        final distSq = diff.length2;
        if (distSq >= minDist * minDist) continue;

        final Vector2 normal;
        final double overlapRatio;
        if (distSq <= 1e-8) {
          // Deterministic separation axis for exact coordinate overlap.
          final angle = (i * 2.399963229728653 + j * 1.1) % (2.0 * pi);
          normal = Vector2(cos(angle), sin(angle));
          overlapRatio = 1.0;
        } else {
          final dist = sqrt(distSq);
          normal = diff / dist;
          overlapRatio = (minDist - dist) / minDist;
        }

        final push = strength * overlapRatio * clampedDt;
        deltas[i] += normal * push;
        deltas[j] -= normal * push;
      }
    }

    for (var i = 0; i < enemies.length; i++) {
      final enemy = enemies[i];
      if (enemy.isDead || enemy.isDummy) continue;
      final delta = deltas[i];
      if (delta.length2 <= 1e-10) continue;
      final resolved = ArenaGeometry.resolveCircleMove(
        from: enemy.position,
        delta: delta,
        radius: enemy.radius,
        bounds: arena,
      );
      enemy.position = resolved.position;
    }
  }

  /// Finds a position strictly inside [arena.playableRect] (padded from walls),
  /// outside all solid obstacles, and separated from [existingPositions] and
  /// an optional [avoidCenter] clearance zone.
  static Vector2 findSafeSpawnPosition({
    required Vector2 preferred,
    required double radius,
    required ArenaBounds arena,
    List<Vector2> existingPositions = const [],
    List<double> existingRadii = const [],
    Vector2? avoidCenter,
    double avoidRadius = 0.0,
  }) {
    final rect = arena.playableRect;
    final margin = radius + 16.0;
    final minX = rect.left + margin <= rect.right - margin
        ? rect.left + margin
        : rect.left + radius;
    final maxX = rect.left + margin <= rect.right - margin
        ? rect.right - margin
        : rect.right - radius;
    final minY = rect.top + margin <= rect.bottom - margin
        ? rect.top + margin
        : rect.top + radius;
    final maxY = rect.top + margin <= rect.bottom - margin
        ? rect.bottom - margin
        : rect.bottom - radius;

    bool isValid(Vector2 candidate) {
      if (candidate.x < minX ||
          candidate.x > maxX ||
          candidate.y < minY ||
          candidate.y > maxY) {
        return false;
      }
      for (final obs in arena.obstacles) {
        final cx = candidate.x.clamp(obs.left, obs.right);
        final cy = candidate.y.clamp(obs.top, obs.bottom);
        final dx = candidate.x - cx;
        final dy = candidate.y - cy;
        final pad = radius + 8.0;
        if (dx * dx + dy * dy < pad * pad) return false;
      }
      if (avoidCenter != null && avoidRadius > 0.0) {
        final minPlayerDist = avoidRadius + radius;
        if (candidate.distanceToSquared(avoidCenter) <
            minPlayerDist * minPlayerDist) {
          return false;
        }
      }
      for (var i = 0; i < existingPositions.length; i++) {
        final otherRadius = i < existingRadii.length
            ? existingRadii[i]
            : radius;
        final minGap = radius + otherRadius + 12.0;
        if (candidate.distanceToSquared(existingPositions[i]) <
            minGap * minGap) {
          return false;
        }
      }
      return true;
    }

    final clampedPreferred = Vector2(
      preferred.x.clamp(minX, maxX),
      preferred.y.clamp(minY, maxY),
    );
    if (isValid(clampedPreferred)) {
      return clampedPreferred;
    }

    // Search expanding rings around preferred point.
    for (var ring = 1; ring <= 8; ring++) {
      final dist = ring * 26.0;
      const samples = 16;
      for (var s = 0; s < samples; s++) {
        final angle = (s / samples) * 2.0 * pi;
        final candidate = Vector2(
          (clampedPreferred.x + cos(angle) * dist).clamp(minX, maxX),
          (clampedPreferred.y + sin(angle) * dist).clamp(minY, maxY),
        );
        if (isValid(candidate)) {
          return candidate;
        }
      }
    }

    // Fallback: relax strictly inside playableRect and outside obstacles.
    return ArenaGeometry.resolveCircleMove(
      from: clampedPreferred,
      delta: Vector2.zero(),
      radius: radius,
      bounds: arena,
    ).position;
  }

  EnemyThreatHitbox? _updateDummy(
    EnemyInstance dummy,
    double effectiveDt,
    Vector2 playerPos,
  ) {
    dummy.velocity = Vector2.zero();
    final toPlayer = playerPos - dummy.position;
    final dirToPlayer = toPlayer.length2 > 1e-6
        ? toPlayer.normalized()
        : Vector2(-1.0, 0.0);

    switch (dummy.aiState) {
      case EnemyAIState.idle:
      case EnemyAIState.chase:
      case EnemyAIState.dead:
        dummy.aiState = EnemyAIState.idle;
        dummy.activeTelegraph = null;
        dummy.facing = dirToPlayer;
        dummy.attackCooldown -= effectiveDt;
        if (dummy.attackCooldown <= 0.0) {
          _enterTelegraph(
            dummy,
            EnemyAttackPattern.dummySwing,
            playerPos,
            dirToPlayer,
            null,
          );
        }
        return null;

      case EnemyAIState.telegraph:
        dummy.stateTimer += effectiveDt;
        final progress = (dummy.stateTimer / max(1e-4, dummy.stateDuration))
            .clamp(0.0, 1.0);
        dummy.activeTelegraph = EnemyTelegraph(
          shape: TelegraphShape.coneSweep,
          origin: dummy.position,
          target: dummy.position + dummy.attackDirection * 46.0,
          radius: 46.0,
          progress: progress,
          arcRadians: pi * 0.85,
          color: GameConstants.imperialGold,
        );
        if (dummy.stateTimer >= dummy.stateDuration) {
          dummy.aiState = EnemyAIState.attack;
          dummy.activeTelegraph = null;
          dummy.stateTimer = 0.0;
          dummy.stateDuration = _bonecoAttackDuration;
          dummy.attackFired = true;
          return EnemyThreatHitbox(
            sourceEnemyId: dummy.id,
            shape: TelegraphShape.coneSweep,
            origin: dummy.position,
            direction: dummy.attackDirection,
            range: 46.0,
            arcRadians: pi * 0.85,
            damage: dummy.type.baseDamage,
          );
        }
        return null;

      case EnemyAIState.attack:
        dummy.stateTimer += effectiveDt;
        final hitbox = EnemyThreatHitbox(
          sourceEnemyId: dummy.id,
          shape: TelegraphShape.coneSweep,
          origin: dummy.position,
          direction: dummy.attackDirection,
          range: 46.0,
          arcRadians: pi * 0.85,
          damage: dummy.type.baseDamage,
        );
        if (dummy.stateTimer >= dummy.stateDuration) {
          dummy.aiState = EnemyAIState.recover;
          dummy.stateTimer = 0.0;
          dummy.stateDuration = _bonecoRecoverDuration;
        }
        return hitbox;

      case EnemyAIState.recover:
        dummy.stateTimer += effectiveDt;
        if (dummy.stateTimer >= dummy.stateDuration) {
          dummy.aiState = EnemyAIState.idle;
          dummy.stateTimer = 0.0;
          dummy.attackCooldown = _bonecoIdleDuration;
        }
        return null;
    }
  }

  void _updateChase(
    EnemyInstance enemy,
    double effectiveDt,
    Vector2 playerPos,
    Vector2 dirToPlayer,
    double distToPlayer,
    ArenaBounds arena,
  ) {
    enemy.activeTelegraph = null;
    enemy.attackCooldown = max(0.0, enemy.attackCooldown - effectiveDt);

    if (enemy.type != EnemyType.mongeEscudo) {
      enemy.facing = dirToPlayer.clone();
    }

    // Decide whether to start a telegraph attack.
    if (enemy.attackCooldown <= 0.0) {
      final pattern = _trySelectPattern(enemy, distToPlayer, dirToPlayer);
      if (pattern != null) {
        _enterTelegraph(enemy, pattern, playerPos, dirToPlayer, arena);
        return;
      }
    }

    // Compute archetype-specific steering.
    final Vector2 moveDir;
    switch (enemy.type) {
      case EnemyType.arqueiroEspiritual:
        if (distToPlayer < 115.0) {
          moveDir = -dirToPlayer;
        } else if (distToPlayer > 200.0) {
          moveDir = dirToPlayer;
        } else {
          // Gentle lateral strafing inside ideal bow range.
          final strafeSign = enemy.id.hashCode.isEven ? 1.0 : -1.0;
          moveDir = Vector2(
            -dirToPlayer.y * strafeSign,
            dirToPlayer.x * strafeSign,
          );
        }
      case EnemyType.assassinoBambu:
        final lateralSign = (enemy.patternIndex + enemy.id.hashCode).isEven
            ? 1.0
            : -1.0;
        final tangent = Vector2(
          -dirToPlayer.y * lateralSign,
          dirToPlayer.x * lateralSign,
        );
        if (distToPlayer > 115.0) {
          moveDir = (dirToPlayer * 0.72 + tangent * 0.68).normalized();
        } else if (distToPlayer < 55.0) {
          moveDir = (-dirToPlayer * 0.35 + tangent * 0.90).normalized();
        } else {
          moveDir = (dirToPlayer * 0.25 + tangent * 0.95).normalized();
        }
      case EnemyType.recrutaSombrio:
      case EnemyType.mongeEscudo:
      case EnemyType.guardaRealLanca:
      case EnemyType.graoMestreBaekho:
      case EnemyType.baekhoClone:
      case EnemyType.bonecoTreino:
        moveDir = distToPlayer > 16.0 ? dirToPlayer : Vector2.zero();
    }

    final speed =
        enemy.type.moveSpeed *
        (enemy.type == EnemyType.graoMestreBaekho && enemy.bossPhase == 2
            ? 1.18
            : 1.0);
    final velocity = moveDir * speed;
    enemy.velocity = velocity;
    _moveInsideArena(enemy, velocity * effectiveDt, arena);
  }

  EnemyAttackPattern? _trySelectPattern(
    EnemyInstance enemy,
    double distToPlayer,
    Vector2 dirToPlayer,
  ) {
    switch (enemy.type) {
      case EnemyType.recrutaSombrio:
      case EnemyType.baekhoClone:
        return distToPlayer <= 60.0 ? EnemyAttackPattern.lunge : null;

      case EnemyType.arqueiroEspiritual:
        return distToPlayer <= 280.0 ? EnemyAttackPattern.spiritArrow : null;

      case EnemyType.mongeEscudo:
        if (distToPlayer > 56.0) return null;
        final facing = enemy.facing.length2 > 1e-8
            ? enemy.facing.normalized()
            : Vector2(-1.0, 0.0);
        return facing.dot(dirToPlayer) >= _mongeBashMinDot
            ? EnemyAttackPattern.shieldBash
            : null;

      case EnemyType.assassinoBambu:
        return distToPlayer <= 150.0 ? EnemyAttackPattern.blinkDash : null;

      case EnemyType.guardaRealLanca:
        final slot = enemy.patternIndex % 2;
        if (slot == 0 && distToPlayer <= 195.0) {
          return EnemyAttackPattern.spearThrust;
        }
        if (slot == 1 && distToPlayer <= 95.0) {
          return EnemyAttackPattern.coneSweep;
        }
        return null;

      case EnemyType.graoMestreBaekho:
        if (enemy.bossPhase == 2) {
          final slot = enemy.patternIndex % 4;
          if (slot == 3) return EnemyAttackPattern.crossWave;
          if (slot == 0) return EnemyAttackPattern.martialDash;
          if (slot == 1) return EnemyAttackPattern.crescentKick;
          return EnemyAttackPattern.axeShockwave;
        } else {
          final slot = enemy.patternIndex % 3;
          if (slot == 0) return EnemyAttackPattern.martialDash;
          if (slot == 1) return EnemyAttackPattern.crescentKick;
          return EnemyAttackPattern.axeShockwave;
        }

      case EnemyType.bonecoTreino:
        return EnemyAttackPattern.dummySwing;
    }
  }

  void _enterTelegraph(
    EnemyInstance enemy,
    EnemyAttackPattern pattern,
    Vector2 playerPos,
    Vector2 dirToPlayer,
    ArenaBounds? arena,
  ) {
    final safeDir = enemy.type == EnemyType.mongeEscudo
        ? (enemy.facing.length2 > 1e-8
              ? enemy.facing.normalized()
              : Vector2(-1.0, 0.0))
        : (dirToPlayer.length2 > 1e-6
              ? dirToPlayer.normalized()
              : Vector2(-1.0, 0.0));
    enemy.aiState = EnemyAIState.telegraph;
    enemy.activePattern = pattern;
    enemy.stateTimer = 0.0;
    enemy.attackFired = false;
    enemy.velocity = Vector2.zero();
    if (enemy.type != EnemyType.mongeEscudo) {
      enemy.facing = safeDir.clone();
    }
    enemy.attackOrigin = enemy.position.clone();
    enemy.attackDirection = safeDir.clone();

    final isBaekhoP2 =
        enemy.type == EnemyType.graoMestreBaekho && enemy.bossPhase == 2;
    switch (pattern) {
      case EnemyAttackPattern.lunge:
        enemy.stateDuration = enemy.type == EnemyType.baekhoClone
            ? baekhoCloneTelegraph
            : recrutaSombrioTelegraph;
        enemy.attackTarget = enemy.position + safeDir * 44.0;
      case EnemyAttackPattern.spiritArrow:
        enemy.stateDuration = arqueiroEspiritualTelegraph;
        enemy.attackTarget = enemy.position + safeDir * 260.0;
      case EnemyAttackPattern.shieldBash:
        enemy.stateDuration = mongeEscudoTelegraph;
        enemy.attackTarget = enemy.position + safeDir * 36.0;
      case EnemyAttackPattern.blinkDash:
        enemy.stateDuration = assassinoBambuTelegraph;
        enemy.attackTarget = enemy.position + safeDir * 78.0;
      case EnemyAttackPattern.spearThrust:
        enemy.stateDuration = guardaRealSpearTelegraph;
        enemy.attackTarget = enemy.position + safeDir * 155.0;
      case EnemyAttackPattern.coneSweep:
        enemy.stateDuration = guardaRealSweepTelegraph;
        enemy.attackTarget = enemy.position + safeDir * 68.0;
      case EnemyAttackPattern.martialDash:
        enemy.stateDuration =
            baekhoDashTelegraph * (isBaekhoP2 ? _phase2CadenceScale : 1.0);
        enemy.attackTarget = enemy.position + safeDir * 110.0;
      case EnemyAttackPattern.crescentKick:
        enemy.stateDuration =
            baekhoCrescentTelegraph * (isBaekhoP2 ? _phase2CadenceScale : 1.0);
        enemy.attackTarget = enemy.position + safeDir * 180.0;
      case EnemyAttackPattern.axeShockwave:
        enemy.stateDuration =
            baekhoShockwaveTelegraph * (isBaekhoP2 ? _phase2CadenceScale : 1.0);
        final rawTarget = playerPos.clone();
        if (arena != null) {
          final r = arena.playableRect;
          enemy.attackTarget = Vector2(
            rawTarget.x.clamp(r.left + 20.0, r.right - 20.0),
            rawTarget.y.clamp(r.top + 20.0, r.bottom - 20.0),
          );
        } else {
          enemy.attackTarget = rawTarget;
        }
      case EnemyAttackPattern.crossWave:
        enemy.stateDuration = baekhoCrossWaveTelegraph;
        enemy.attackTarget = enemy.position + safeDir * 160.0;
      case EnemyAttackPattern.dummySwing:
        enemy.stateDuration = bonecoTreinoTelegraph;
        enemy.attackTarget = enemy.position + safeDir * 46.0;
    }

    enemy.activeTelegraph = _buildTelegraph(enemy, 0.0);
  }

  EnemyTelegraph _buildTelegraph(EnemyInstance enemy, double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    return switch (enemy.activePattern) {
      EnemyAttackPattern.lunge => EnemyTelegraph(
        shape: TelegraphShape.flash,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 26.0,
        progress: clamped,
        color: GameConstants.taegeukCrimson,
      ),
      EnemyAttackPattern.spiritArrow => EnemyTelegraph(
        shape: TelegraphShape.laserLine,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 4.0,
        progress: clamped,
        color: GameConstants.taegeukCrimson,
      ),
      EnemyAttackPattern.shieldBash => EnemyTelegraph(
        shape: TelegraphShape.coneSweep,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 36.0,
        progress: clamped,
        arcRadians: pi * 0.85,
        color: GameConstants.taegeukCrimson,
      ),
      EnemyAttackPattern.blinkDash => EnemyTelegraph(
        shape: TelegraphShape.flash,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 22.0,
        progress: clamped,
        color: GameConstants.imperialGold,
      ),
      EnemyAttackPattern.spearThrust => EnemyTelegraph(
        shape: TelegraphShape.laserLine,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 12.0,
        progress: clamped,
        color: GameConstants.taegeukCrimson,
      ),
      EnemyAttackPattern.coneSweep => EnemyTelegraph(
        shape: TelegraphShape.coneSweep,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 68.0,
        progress: clamped,
        arcRadians: pi,
        color: GameConstants.taegeukCrimson,
      ),
      EnemyAttackPattern.martialDash => EnemyTelegraph(
        shape: TelegraphShape.laserLine,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 14.0,
        progress: clamped,
        color: GameConstants.royalBlue,
      ),
      EnemyAttackPattern.crescentKick => EnemyTelegraph(
        shape: TelegraphShape.flash,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 32.0,
        progress: clamped,
        color: GameConstants.royalBlue,
      ),
      EnemyAttackPattern.axeShockwave => EnemyTelegraph(
        shape: TelegraphShape.circleAoe,
        origin: enemy.attackTarget,
        target: enemy.attackTarget,
        radius: 64.0,
        progress: clamped,
        color: GameConstants.taegeukCrimson,
      ),
      EnemyAttackPattern.crossWave => EnemyTelegraph(
        shape: TelegraphShape.crossWave,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 150.0,
        progress: clamped,
        color: GameConstants.imperialGold,
      ),
      EnemyAttackPattern.dummySwing => EnemyTelegraph(
        shape: TelegraphShape.coneSweep,
        origin: enemy.position,
        target: enemy.attackTarget,
        radius: 46.0,
        progress: clamped,
        arcRadians: pi * 0.85,
        color: GameConstants.imperialGold,
      ),
    };
  }

  void _updateTelegraph(
    EnemyInstance enemy,
    double effectiveDt,
    ArenaBounds arena, {
    required void Function(
      EnemyThreatHitbox? hitbox,
      List<EnemyProjectileSpec> projectiles,
    )
    onAttackTick,
  }) {
    enemy.stateTimer += effectiveDt;
    enemy.velocity = Vector2.zero();
    final duration = max(1e-4, enemy.stateDuration);
    final progress = (enemy.stateTimer / duration).clamp(0.0, 1.0);
    enemy.activeTelegraph = _buildTelegraph(enemy, progress);

    if (enemy.stateTimer + 1e-9 >= duration) {
      enemy.aiState = EnemyAIState.attack;
      enemy.activeTelegraph = null;
      enemy.stateTimer = 0.0;
      enemy.stateDuration = _attackDurationFor(enemy.activePattern);
      enemy.attackFired = false;
      final res = _executeAttackTick(
        enemy,
        min(effectiveDt, enemy.stateDuration),
        arena,
      );
      onAttackTick(res.hitbox, res.projectiles);
    }
  }

  ({EnemyThreatHitbox? hitbox, List<EnemyProjectileSpec> projectiles})
  _updateAttack(EnemyInstance enemy, double effectiveDt, ArenaBounds arena) {
    enemy.stateTimer += effectiveDt;
    final res = _executeAttackTick(enemy, effectiveDt, arena);

    if (enemy.stateTimer + 1e-9 >= max(1e-4, enemy.stateDuration)) {
      enemy.aiState = EnemyAIState.recover;
      enemy.velocity = Vector2.zero();
      enemy.stateTimer = 0.0;
      enemy.stateDuration = _recoverDurationFor(enemy);
      enemy.patternIndex += 1;
    }

    return res;
  }

  ({EnemyThreatHitbox? hitbox, List<EnemyProjectileSpec> projectiles})
  _executeAttackTick(
    EnemyInstance enemy,
    double effectiveDt,
    ArenaBounds arena,
  ) {
    final dir = enemy.attackDirection;
    final projectiles = <EnemyProjectileSpec>[];
    EnemyThreatHitbox? hitbox;

    switch (enemy.activePattern) {
      case EnemyAttackPattern.lunge:
        final vel = dir * 235.0;
        enemy.velocity = vel;
        _moveInsideArena(enemy, vel * effectiveDt, arena);
        hitbox = EnemyThreatHitbox(
          sourceEnemyId: enemy.id,
          shape: TelegraphShape.flash,
          origin: enemy.position,
          direction: dir,
          range: 24.0,
          arcRadians: pi * 0.95,
          damage: enemy.type.baseDamage,
        );

      case EnemyAttackPattern.spiritArrow:
        enemy.velocity = Vector2.zero();
        if (!enemy.attackFired) {
          enemy.attackFired = true;
          projectiles.add(
            EnemyProjectileSpec(
              origin: enemy.position + dir * (enemy.radius + 4.0),
              velocity: dir * _arrowSpeed,
              radius: 5.0,
              damage: enemy.type.baseDamage,
              color: GameConstants.taegeukCrimson,
            ),
          );
        }

      case EnemyAttackPattern.shieldBash:
        final vel = dir * 85.0;
        enemy.velocity = vel;
        _moveInsideArena(enemy, vel * effectiveDt, arena);
        hitbox = EnemyThreatHitbox(
          sourceEnemyId: enemy.id,
          shape: TelegraphShape.coneSweep,
          origin: enemy.position,
          direction: dir,
          range: 36.0,
          arcRadians: pi * 0.85,
          damage: enemy.type.baseDamage,
        );

      case EnemyAttackPattern.blinkDash:
        final vel = dir * 420.0;
        enemy.velocity = vel;
        _moveInsideArena(enemy, vel * effectiveDt, arena);
        hitbox = EnemyThreatHitbox(
          sourceEnemyId: enemy.id,
          shape: TelegraphShape.flash,
          origin: enemy.position,
          direction: dir,
          range: 22.0,
          arcRadians: 2.0 * pi,
          damage: enemy.type.baseDamage,
        );

      case EnemyAttackPattern.spearThrust:
        final vel = dir * 360.0;
        enemy.velocity = vel;
        _moveInsideArena(enemy, vel * effectiveDt, arena);
        hitbox = EnemyThreatHitbox(
          sourceEnemyId: enemy.id,
          shape: TelegraphShape.laserLine,
          origin: enemy.position,
          direction: dir,
          range: 34.0,
          arcRadians: pi * 0.6,
          damage: 18,
        );

      case EnemyAttackPattern.coneSweep:
        enemy.velocity = Vector2.zero();
        hitbox = EnemyThreatHitbox(
          sourceEnemyId: enemy.id,
          shape: TelegraphShape.coneSweep,
          origin: enemy.position,
          direction: dir,
          range: 68.0,
          arcRadians: pi,
          damage: 20,
        );

      case EnemyAttackPattern.martialDash:
        final vel = dir * (enemy.bossPhase == 2 ? 450.0 : 390.0);
        enemy.velocity = vel;
        _moveInsideArena(enemy, vel * effectiveDt, arena);
        hitbox = EnemyThreatHitbox(
          sourceEnemyId: enemy.id,
          shape: TelegraphShape.laserLine,
          origin: enemy.position,
          direction: dir,
          range: 30.0,
          arcRadians: 2.0 * pi,
          damage: 20,
        );

      case EnemyAttackPattern.crescentKick:
        enemy.velocity = Vector2.zero();
        if (!enemy.attackFired) {
          enemy.attackFired = true;
          final angles = enemy.bossPhase == 2 ? [-0.26, 0.0, 0.26] : [0.0];
          final baseColor = enemy.bossPhase == 2
              ? GameConstants.imperialGold
              : GameConstants.royalBlue;
          for (final angle in angles) {
            final rotated = _rotateVector(dir, angle);
            projectiles.add(
              EnemyProjectileSpec(
                origin: enemy.position + rotated * (enemy.radius + 6.0),
                velocity: rotated * _crescentSpeed,
                radius: 9.0,
                damage: 18,
                color: baseColor,
              ),
            );
          }
        }

      case EnemyAttackPattern.axeShockwave:
        enemy.velocity = Vector2.zero();
        hitbox = EnemyThreatHitbox(
          sourceEnemyId: enemy.id,
          shape: TelegraphShape.circleAoe,
          origin: enemy.attackTarget,
          direction: dir,
          range: 64.0,
          arcRadians: 2.0 * pi,
          damage: 24,
        );

      case EnemyAttackPattern.crossWave:
        enemy.velocity = Vector2.zero();
        if (!enemy.attackFired) {
          enemy.attackFired = true;
          const trigrams = [Trigram.geon, Trigram.ri, Trigram.gam, Trigram.gon];
          for (var i = 0; i < 4; i++) {
            final armDir = _rotateVector(Vector2(1.0, 0.0), i * (pi * 0.5));
            projectiles.add(
              EnemyProjectileSpec(
                origin: enemy.position + armDir * (enemy.radius + 6.0),
                velocity: armDir * _crossWaveSpeed,
                radius: 9.0,
                damage: 20,
                color: trigrams[i].color,
              ),
            );
          }
        }

      case EnemyAttackPattern.dummySwing:
        break;
    }

    return (hitbox: hitbox, projectiles: projectiles);
  }

  void _updateRecover(EnemyInstance enemy, double effectiveDt) {
    enemy.velocity = Vector2.zero();
    enemy.stateTimer += effectiveDt;
    if (enemy.stateTimer + 1e-9 >= max(1e-4, enemy.stateDuration)) {
      enemy.aiState = EnemyAIState.chase;
      enemy.stateTimer = 0.0;
      enemy.stateDuration = 0.0;
      enemy.attackCooldown = _cooldownFor(enemy);
    }
  }

  List<EnemyInstance> _spawnMiniBossReinforcements(
    EnemyInstance boss,
    Vector2 playerPos,
    ArenaBounds arena,
  ) {
    final occupied = <Vector2>[boss.position];
    final radii = <double>[boss.radius];
    final spawns = <EnemyInstance>[];

    for (final (type, offset) in [
      (EnemyType.recrutaSombrio, Vector2(-72.0, -36.0)),
      (EnemyType.arqueiroEspiritual, Vector2(72.0, 36.0)),
    ]) {
      final pos = findSafeSpawnPosition(
        preferred: boss.position + offset,
        radius: type.radius,
        arena: arena,
        existingPositions: occupied,
        existingRadii: radii,
        avoidCenter: playerPos,
        avoidRadius: 48.0,
      );
      occupied.add(pos);
      radii.add(type.radius);
      _summonCounter += 1;
      spawns.add(
        EnemyInstance.create(
          id: '${boss.id}_reinf_$_summonCounter',
          type: type,
          position: pos,
          isSummon: true,
          initialCooldown: 0.45,
        ),
      );
    }
    return spawns;
  }

  List<EnemyInstance> _spawnBaekhoClones(
    EnemyInstance boss,
    Vector2 playerPos,
    ArenaBounds arena,
  ) {
    final occupied = <Vector2>[boss.position];
    final radii = <double>[boss.radius];
    final clones = <EnemyInstance>[];

    for (final offset in [Vector2(-68.0, -40.0), Vector2(68.0, 40.0)]) {
      final pos = findSafeSpawnPosition(
        preferred: boss.position + offset,
        radius: EnemyType.baekhoClone.radius,
        arena: arena,
        existingPositions: occupied,
        existingRadii: radii,
        avoidCenter: playerPos,
        avoidRadius: 40.0,
      );
      occupied.add(pos);
      radii.add(EnemyType.baekhoClone.radius);
      _summonCounter += 1;
      clones.add(
        EnemyInstance.create(
          id: '${boss.id}_clone_$_summonCounter',
          type: EnemyType.baekhoClone,
          position: pos,
          isSummon: true,
          initialCooldown: 0.35,
        ),
      );
    }
    return clones;
  }

  void _moveInsideArena(EnemyInstance enemy, Vector2 delta, ArenaBounds arena) {
    final resolved = ArenaGeometry.resolveCircleMove(
      from: enemy.position,
      delta: delta,
      radius: enemy.radius,
      bounds: arena,
    );
    enemy.position = resolved.position;
  }

  static double _attackDurationFor(EnemyAttackPattern pattern) =>
      switch (pattern) {
        EnemyAttackPattern.lunge => 0.18,
        EnemyAttackPattern.spiritArrow => 0.14,
        EnemyAttackPattern.shieldBash => 0.22,
        EnemyAttackPattern.blinkDash => 0.16,
        EnemyAttackPattern.spearThrust => 0.26,
        EnemyAttackPattern.coneSweep => 0.24,
        EnemyAttackPattern.martialDash => 0.20,
        EnemyAttackPattern.crescentKick => 0.18,
        EnemyAttackPattern.axeShockwave => 0.22,
        EnemyAttackPattern.crossWave => 0.20,
        EnemyAttackPattern.dummySwing => _bonecoAttackDuration,
      };

  static double _recoverDurationFor(EnemyInstance enemy) {
    final base = switch (enemy.type) {
      EnemyType.recrutaSombrio => 0.55,
      EnemyType.arqueiroEspiritual => 0.85,
      EnemyType.mongeEscudo => 0.75,
      EnemyType.assassinoBambu => 0.50,
      EnemyType.guardaRealLanca => 0.65,
      EnemyType.graoMestreBaekho => 0.55,
      EnemyType.baekhoClone => 0.55,
      EnemyType.bonecoTreino => _bonecoRecoverDuration,
    };
    return enemy.type == EnemyType.graoMestreBaekho && enemy.bossPhase == 2
        ? base * _phase2RecoveryScale
        : base;
  }

  static double _cooldownFor(EnemyInstance enemy) => switch (enemy.type) {
    EnemyType.recrutaSombrio => 0.35,
    EnemyType.arqueiroEspiritual => 0.55,
    EnemyType.mongeEscudo => 0.45,
    EnemyType.assassinoBambu => 0.40,
    EnemyType.guardaRealLanca => 0.35,
    EnemyType.graoMestreBaekho => enemy.bossPhase == 2 ? 0.15 : 0.30,
    EnemyType.baekhoClone => 0.35,
    EnemyType.bonecoTreino => _bonecoIdleDuration,
  };

  static Vector2 _rotateVector(Vector2 v, double radians) {
    final c = cos(radians);
    final s = sin(radians);
    return Vector2(v.x * c - v.y * s, v.x * s + v.y * c);
  }

  static Vector2 _rotateToward(
    Vector2 current,
    Vector2 target,
    double maxRadians,
  ) {
    final cur = current.length2 > 1e-8
        ? current.normalized()
        : Vector2(-1.0, 0.0);
    final tgt = target.length2 > 1e-8 ? target.normalized() : cur;
    final curAngle = atan2(cur.y, cur.x);
    final tgtAngle = atan2(tgt.y, tgt.x);
    var delta = tgtAngle - curAngle;
    while (delta > pi) {
      delta -= 2.0 * pi;
    }
    while (delta < -pi) {
      delta += 2.0 * pi;
    }
    final step = delta.clamp(-maxRadians, maxRadians);
    final nextAngle = curAngle + step;
    return Vector2(cos(nextAngle), sin(nextAngle));
  }
}
