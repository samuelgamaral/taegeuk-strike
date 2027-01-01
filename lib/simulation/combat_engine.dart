import 'dart:collection';
import 'dart:math';

import 'package:flame/extensions.dart';

import '../core/constants.dart';
import '../models/belt_and_meta.dart';
import '../models/boon.dart';
import '../models/hero_build.dart';
import 'arena_geometry.dart';
import 'movement_controller.dart';

/// Active elemental and crowd-control timers attached to a [CombatTarget].
class StatusEffects {
  StatusEffects({
    this.burnTimer = 0.0,
    this.burnDps = 0.0,
    this.chillTimer = 0.0,
    this.freezeTimer = 0.0,
    this.stunTimer = 0.0,
    this.kiMarkTimer = 0.0,
    this.burnDamageCarry = 0.0,
  });

  double burnTimer;
  double burnDps;
  double chillTimer;
  double freezeTimer;
  double stunTimer;
  double kiMarkTimer;

  /// Fractional burn damage accumulated across sub-second frames so 60 FPS
  /// ticks never round DoT damage down to zero.
  double burnDamageCarry;

  bool get isBurning => burnTimer > 0.0;
  bool get isChilled => chillTimer > 0.0;
  bool get isFrozen => freezeTimer > 0.0;
  bool get isStunned => stunTimer > 0.0;
  bool get isMarked => kiMarkTimer > 0.0;

  /// True when any status qualifying for Gon *Postura Inabalável* is active.
  bool get hasControlOrMark => isMarked || isStunned || isChilled || isFrozen;

  /// Movement multiplier: `0.0` when frozen/stunned, `0.7` when chilled, else `1.0`.
  double get speedMultiplier {
    if (isFrozen || isStunned) return 0.0;
    if (isChilled) return 0.7;
    return 1.0;
  }

  /// Attack cadence multiplier matching Chill's `-30%` attack/speed slow.
  double get attackSpeedMultiplier => speedMultiplier;

  void applyBurn({required double duration, required double dps}) {
    if (duration <= 0.0 || dps <= 0.0) return;
    burnTimer = max(burnTimer, duration);
    burnDps = max(burnDps, dps);
  }

  void applyChill(double duration) {
    if (duration <= 0.0) return;
    chillTimer = max(chillTimer, duration);
  }

  void applyFreeze(double duration) {
    if (duration <= 0.0) return;
    freezeTimer = max(freezeTimer, duration);
  }

  void applyStun(double duration) {
    if (duration <= 0.0) return;
    stunTimer = max(stunTimer, duration);
  }

  void applyKiMark([double duration = GameConstants.kiMarkDuration]) {
    if (duration <= 0.0) return;
    kiMarkTimer = max(kiMarkTimer, duration);
  }

  void clear() {
    burnTimer = 0.0;
    burnDps = 0.0;
    chillTimer = 0.0;
    freezeTimer = 0.0;
    stunTimer = 0.0;
    kiMarkTimer = 0.0;
    burnDamageCarry = 0.0;
  }
}

/// Mutable combat surface shared by enemies and the Dojang training dummy.
///
/// Kept non-final with minimal public surface so Task 5's `EnemyInstance` can
/// cleanly `extend` or `implement CombatTarget`.
class CombatTarget {
  CombatTarget({
    required this.id,
    required Vector2 position,
    Vector2? velocity,
    this.radius = 12.0,
    required this.hp,
    int? maxHp,
    Vector2? facing,
    this.hasFrontalShield = false,
    this.shieldBrokenTimer = 0.0,
    StatusEffects? status,
    this.isBoss = false,
    this.isDummy = false,
  }) : position = position.clone(),
       velocity = velocity?.clone() ?? Vector2.zero(),
       maxHp = maxHp ?? hp,
       facing = _normalizeFacing(facing),
       status = status ?? StatusEffects();

  final String id;
  Vector2 position;
  Vector2 velocity;
  double radius;
  int hp;
  int maxHp;
  Vector2 facing;
  bool hasFrontalShield;
  double shieldBrokenTimer;
  final StatusEffects status;
  bool isBoss;
  bool isDummy;

  static Vector2 _normalizeFacing(Vector2? raw) {
    if (raw == null || raw.length2 <= 1e-8) return Vector2(-1.0, 0.0);
    return raw.normalized();
  }
}

/// Outcome returned by [CombatEngine.resolveMeleeHit] and [CombatEngine.resolveKiHit].
class HitResult {
  const HitResult({
    required this.damage,
    required this.isCrit,
    required this.isWallSlam,
    required this.guardBlocked,
    required this.guardBroken,
    required this.killed,
    this.triggeredEffects = const [],
    this.chainHits = const [],
  });

  final int damage;
  final bool isCrit;
  final bool isWallSlam;
  final bool guardBlocked;
  final bool guardBroken;
  final bool killed;
  final List<String> triggeredEffects;
  final List<({String targetId, int damage})> chainHits;
}

/// Ground area hazard spawned by Dash Boons (*Rastro Incandescente* / *Fluxo Sereno*).
enum HazardKind { ember, frost }

class HazardZone {
  HazardZone({
    required this.kind,
    required Vector2 position,
    required this.radius,
    required this.remainingTime,
    required this.damagePerSecond,
    this.statusDuration = 0.0,
  }) : position = position.clone();

  final HazardKind kind;
  final Vector2 position;
  final double radius;
  double remainingTime;
  final double damagePerSecond;
  final double statusDuration;

  bool get isExpired => remainingTime <= 0.0;
}

/// Output emitted by [CombatEngine.onDashStart].
class DashStartResult {
  const DashStartResult({
    this.shieldGranted = 0,
    this.newShield = 0,
    this.lightningHits = const [],
    this.spawnedHazards = const [],
    this.triggeredEffects = const [],
  });

  final int shieldGranted;
  final int newShield;
  final List<({String targetId, int damage, bool killed})> lightningHits;
  final List<HazardZone> spawnedHazards;
  final List<String> triggeredEffects;
}

/// Output emitted by [CombatEngine.onPerfectDodge].
class PerfectDodgeResult {
  const PerfectDodgeResult({
    required this.healedHp,
    required this.frozeAttacker,
    this.freezeDuration = 0.0,
    this.triggeredEffects = const [],
  });

  final int healedHp;
  final bool frozeAttacker;
  final double freezeDuration;
  final List<String> triggeredEffects;
}

/// Output emitted by [CombatEngine.onRoomClear].
class RoomClearResult {
  const RoomClearResult({
    required this.healedHp,
    required this.shieldAllowanceReset,
    required this.maxHpBonusMultiplier,
    this.triggeredEffects = const [],
  });

  final int healedHp;
  final bool shieldAllowanceReset;
  final double maxHpBonusMultiplier;
  final List<String> triggeredEffects;
}

/// Pure-Dart combat resolution engine handling kicks, *Kihap* Ki projectiles,
/// knockback/Wall-Slams, status effect ticking, player damage mitigation, and
/// all 16 Trigram Boons for **Taegeuk Strike**.
///
/// NOTE: [AttackSwingEvent.damageScale] emitted by `MovementController` (Task 3)
/// **already includes** the `1.5x` Counter-Attack multiplier when
/// `isCounterEmpowered` is `true`. This engine never multiplies by `1.5x` again.
class CombatEngine {
  static const double baseKickDamage = 18.0;
  static const double baseKiDamage = 20.0;
  static const double guardBreakDuration = 3.0;
  static const double frontalShieldDotThreshold = 0.25;

  // Geon tuning
  static const int furyGeonChainDamage = 10;
  static const double furyGamFreezeDuration = 0.5;
  static const double chainLightningRange = 95.0;
  static const int chainLightningMaxHops = 2;
  static const double chainLightningBaseDamage = 10.0;
  static const double passoDoTrovaoRadius = 56.0;
  static const double passoDoTrovaoBaseDamage = 14.0;
  static const int kihapExtraBounces = 2;
  static const double kihapBounceRange = 110.0;
  static const double ventoCelesteSpeedFactor = 1.15;

  // Ri tuning
  static const double chamaDoDragaoBurnDuration = 3.0;
  static const double chamaDoDragaoBurnDps = 8.0;
  static const double emberHazardRadius = 26.0;
  static const double emberHazardLifetime = 2.5;
  static const double emberHazardDps = 6.0;
  static const double tornadoSolarMinRadius = 72.0;
  static const double tornadoSolarBurnDuration = 3.0;
  static const double tornadoSolarBurnDps = 10.0;
  static const double tornadoSolarSplashDamage = 12.0;
  static const double burnExplosionRadius = 60.0;
  static const double burnExplosionBaseDamage = 24.0;

  // Gam tuning
  static const double mareGelidaChillDuration = 2.5;
  static const double frostWakeRadius = 26.0;
  static const double frostWakeLifetime = 2.5;
  static const double frostWakeChillDuration = 2.0;
  static const int fluxoSerenoBaseHeal = 8;
  static const double fluxoSerenoBaseFreezeDuration = 1.2;
  static const double ondaDeLotusRadius = 64.0;
  static const double ondaDeLotusChillDuration = 2.5;
  static const double ondaDeLotusSplashDamage = 10.0;
  static const int fonteDaMontanhaBaseHeal = 12;
  static const double fonteDaMontanhaMaxHpMultiplier = 1.15;

  // Gon tuning
  static const double forcaDaRochaKnockbackMultiplier = 1.35;
  static const int forcaDaRochaExtraWallSlam = 30;
  static const int jadeShieldBaseGrant = 15;
  static const int jadeShieldCap = 20;
  static const double terremotoBaseStunDuration = 1.0;
  static const double terremotoRadiusMultiplier = 1.35;
  static const double posturaDamageBonus = 0.30;
  static const double posturaIncomingReduction = 0.15;

  int _roomJadeShieldGranted = 0;

  /// Shield HP granted by *Muralha de Jade* so far in the current room.
  int get roomJadeShieldGranted => _roomJadeShieldGranted;

  /// Resets per-room Boon allowances (called by [onRoomClear] and room setup).
  void resetRoomState() {
    _roomJadeShieldGranted = 0;
  }

  /// Extra dash charges provided by Geon *Vento Celeste*.
  ///
  /// Already applied inside `MovementController` (Task 3); exposed here for
  /// inspection/UI without double-applying.
  static int ventoCelesteExtraDashCharges(List<EquippedBoon> boons) =>
      _findBoon(boons, BoonId.ventoCeleste) != null ? 1 : 0;

  /// Movement speed multiplier provided by Geon *Vento Celeste*.
  ///
  /// Already applied inside `MovementController` (Task 3); exposed here for
  /// inspection/UI without double-applying.
  static double ventoCelesteSpeedMultiplier(List<EquippedBoon> boons) =>
      _findBoon(boons, BoonId.ventoCeleste) != null
      ? ventoCelesteSpeedFactor
      : 1.0;

  /// Effective Special AoE radius accounting for Gon *Terremoto Naeryo*.
  static double specialRadiusFor({
    required double baseRadius,
    required List<EquippedBoon> boons,
  }) => _findBoon(boons, BoonId.terremotoNaeryo) != null
      ? baseRadius * terremotoRadiusMultiplier
      : baseRadius;

  /// Effective reach for [swing], widening `FighterAction.special` when
  /// *Terremoto Naeryo* is equipped.
  static double effectiveSwingRange({
    required AttackSwingEvent swing,
    required List<EquippedBoon> boons,
  }) => swing.action == FighterAction.special
      ? specialRadiusFor(baseRadius: swing.range, boons: boons)
      : swing.range;

  /// Checks whether [target] lies inside [swing]'s reach and angular arc.
  static bool isTargetInSwingArc({
    required AttackSwingEvent swing,
    required CombatTarget target,
    required List<EquippedBoon> boons,
  }) {
    final toTarget = target.position - swing.origin;
    final targetRadius = max(0.0, target.radius);
    final reach =
        effectiveSwingRange(swing: swing, boons: boons) + targetRadius;
    final distSq = toTarget.length2;
    if (distSq > reach * reach) return false;
    if (swing.minRangeExclusive > 0.0) {
      final minReach = swing.minRangeExclusive + targetRadius;
      if (distSq <= minReach * minReach) return false;
    }
    if (swing.arcRadians >= 2.0 * pi - 1e-4 || distSq <= 1e-8) return true;

    final dir = swing.direction.length2 > 1e-8
        ? swing.direction.normalized()
        : Vector2(1.0, 0.0);
    final targetDir = toTarget / sqrt(distSq);
    final dot = dir.dot(targetDir).clamp(-1.0, 1.0);
    return acos(dot) <= swing.arcRadians * 0.5 + 1e-6;
  }

  /// Max player HP including Constellation `bonusMaxHp`, Gam *Fonte da Montanha*
  /// (+15%), and explicit run-level [ginsengBonusHp].
  static int computeMaxHp({
    required MetaProgress meta,
    required List<EquippedBoon> boons,
    int ginsengBonusHp = 0,
    HeroBuildStats? buildStats,
  }) {
    final stats = buildStats ?? ConstellationStatsResolver.resolve(meta);
    final base = GameConstants.baseMaxHp + stats.bonusMaxHp;
    final hasFonte = _findBoon(boons, BoonId.fonteDaMontanha) != null;
    final scaled = hasFonte
        ? (base * fonteDaMontanhaMaxHpMultiplier).round()
        : base;
    return scaled + max(0, ginsengBonusHp);
  }

  /// Resolves a melee kick, dash-kick, Special (*Momdollyo*), or Fury swing
  /// against [target], including guard blocking/breaking, crits, Ki Mark,
  /// *Postura Inabalável*, kick/special Boons, class passives, and
  /// *Espírito Ardente* on kill.
  ///
  /// When resolving a single multi-target `FighterAction.special` swing across
  /// multiple enemies, pass full [allTargets] on every hit (so *Espírito
  /// Ardente* can explode any killed burning target) and set
  /// [triggerSpecialAoE] to `true` only on the first hit to avoid duplicate
  /// *Tornado Solar* splash damage.
  HitResult resolveMeleeHit({
    required AttackSwingEvent swing,
    required CombatTarget target,
    required List<CombatTarget> allTargets,
    required MetaProgress meta,
    required List<EquippedBoon> boons,
    required Random rng,
    bool triggerSpecialAoE = true,
    HeroBuildStats? buildStats,
  }) {
    final stats = buildStats ?? ConstellationStatsResolver.resolve(meta);
    final triggeredEffects = <String>[];
    final chainHits = <({String targetId, int damage})>[];
    final pendingExplosions = Queue<CombatTarget>();

    var rawDamage = baseKickDamage * swing.damageScale * stats.damageMultiplier;

    if (swing.isCounterEmpowered) {
      // swing.damageScale already carries the counter bonus from MovementController.
      triggeredEffects.add('counterAttack');
    }

    final isSpecial = swing.action == FighterAction.special;
    final guardActive =
        target.hasFrontalShield && target.shieldBrokenTimer <= 0.0;
    if (isSpecial && stats.hasStaffGuardBonus && guardActive) {
      rawDamage *= 1.25;
      triggeredEffects.add('mongeBastaoGuardBonus');
    }

    if (target.status.isMarked) {
      rawDamage *= 1.0 + GameConstants.kiMarkDamageBonus;
      triggeredEffects.add('kiMark');
    }

    final postura = _findBoon(boons, BoonId.posturaInabalavel);
    if (postura != null && target.status.hasControlOrMark) {
      rawDamage *= 1.0 + posturaDamageBonus * postura.powerScale;
      triggeredEffects.add('posturaInabalavel');
    }

    final isCrit = _rollCrit(stats, rng);
    if (isCrit) {
      rawDamage *= GameConstants.critMultiplier;
      triggeredEffects.add('crit');
    }

    var guardBlocked = false;
    var guardBroken = false;
    if (guardActive) {
      if (swing.breaksGuard) {
        guardBroken = true;
        target.shieldBrokenTimer = guardBreakDuration;
        triggeredEffects.add('guardBroken');
      } else if (_isFrontalHit(swing, target)) {
        guardBlocked = true;
        rawDamage *= 0.5;
        triggeredEffects.add('guardBlocked');
      }
    }

    final damage = max(1, rawDamage.round());
    final killed = _applyDamage(target, damage);

    final isKick = _isKickAction(swing.action);

    // Lutador do Trovão: on-hit Dash-Kick lightning arc to 1 nearest target in 95px.
    if (swing.isDashKick && stats.hasThunderDashArc) {
      final hops = _collectChainTargets(
        origin: target.position,
        allTargets: allTargets,
        excludedIds: {target.id},
        range: chainLightningRange,
        maxCount: 1,
      );
      if (hops.isNotEmpty) {
        triggeredEffects.add('lutadorTrovaoArc');
        final arcDamage = max(
          1,
          (baseKickDamage * 0.50 * stats.damageMultiplier).round(),
        );
        for (final chained in hops) {
          final chainKilled = _applyDamage(chained, arcDamage);
          chainHits.add((targetId: chained.id, damage: arcDamage));
          if (chainKilled && chained.status.isBurning) {
            pendingExplosions.add(chained);
          }
        }
      }
    }

    // Kick-slot Boons.
    if (isKick) {
      final chama = _findBoon(boons, BoonId.chamaDoDragao);
      if (chama != null) {
        target.status.applyBurn(
          duration: chamaDoDragaoBurnDuration,
          dps: chamaDoDragaoBurnDps * chama.powerScale,
        );
        triggeredEffects.add('chamaDoDragao');
      }

      final mare = _findBoon(boons, BoonId.mareGelida);
      if (mare != null) {
        target.status.applyChill(mareGelidaChillDuration * mare.powerScale);
        triggeredEffects.add('mareGelida');
      }

      final relampago = _findBoon(boons, BoonId.chuteRelampago);
      if (relampago != null) {
        final hops = _collectChainTargets(
          origin: target.position,
          allTargets: allTargets,
          excludedIds: {target.id},
          range: chainLightningRange,
          maxCount: chainLightningMaxHops,
        );
        if (hops.isNotEmpty) {
          triggeredEffects.add('chuteRelampago');
          final chainDamage = max(
            1,
            (chainLightningBaseDamage * relampago.powerScale).round(),
          );
          for (final chained in hops) {
            final chainKilled = _applyDamage(chained, chainDamage);
            chainHits.add((targetId: chained.id, damage: chainDamage));
            if (chainKilled && chained.status.isBurning) {
              pendingExplosions.add(chained);
            }
          }
        }
      }
    }

    // Special-slot Boons.
    if (isSpecial) {
      final tornado = _findBoon(boons, BoonId.tornadoSolar);
      if (tornado != null) {
        final burnDps = tornadoSolarBurnDps * tornado.powerScale;
        target.status.applyBurn(
          duration: tornadoSolarBurnDuration,
          dps: burnDps,
        );
        triggeredEffects.add('tornadoSolar');

        if (triggerSpecialAoE) {
          final radius = max(swing.range, tornadoSolarMinRadius);
          final radiusSq = radius * radius;
          final splashDamage = max(
            1,
            (tornadoSolarSplashDamage * tornado.powerScale).round(),
          );
          for (final other in allTargets) {
            if (other.id == target.id || other.hp <= 0) continue;
            if (other.position.distanceToSquared(swing.origin) > radiusSq) {
              continue;
            }
            other.status.applyBurn(
              duration: tornadoSolarBurnDuration,
              dps: burnDps,
            );
            final splashKilled = _applyDamage(other, splashDamage);
            chainHits.add((targetId: other.id, damage: splashDamage));
            if (splashKilled && other.status.isBurning) {
              pendingExplosions.add(other);
            }
          }
        }
      }

      final terremoto = _findBoon(boons, BoonId.terremotoNaeryo);
      if (terremoto != null) {
        target.status.applyStun(
          terremotoBaseStunDuration * terremoto.powerScale,
        );
        triggeredEffects.add('terremotoNaeryo');
      }
    }

    // Taegeuk Fury (spec §5.4 #5): effect follows the dominant Trigram.
    if (swing.action == FighterAction.fury) {
      switch (dominantTrigram(boons)) {
        case Trigram.geon:
          final hops = _collectChainTargets(
            origin: target.position,
            allTargets: allTargets,
            excludedIds: {target.id},
            range: chainLightningRange,
            maxCount: 1,
          );
          for (final chained in hops) {
            final chainKilled = _applyDamage(chained, furyGeonChainDamage);
            chainHits.add((targetId: chained.id, damage: furyGeonChainDamage));
            if (chainKilled && chained.status.isBurning) {
              pendingExplosions.add(chained);
            }
          }
          triggeredEffects.add('fury_geon');
        case Trigram.ri:
          target.status.applyBurn(
            duration: chamaDoDragaoBurnDuration,
            dps: chamaDoDragaoBurnDps,
          );
          triggeredEffects.add('fury_ri');
        case Trigram.gam:
          target.status.applyChill(mareGelidaChillDuration);
          if (!target.isBoss) target.status.applyFreeze(furyGamFreezeDuration);
          triggeredEffects.add('fury_gam');
        case Trigram.gon:
          target.status.applyStun(target.isBoss ? 0.5 : 1.0);
          triggeredEffects.add('fury_gon');
        case null:
          break;
      }
    }

    if (killed && target.status.isBurning) {
      pendingExplosions.add(target);
    }

    final espirito = _findBoon(boons, BoonId.espiritoArdente);
    if (espirito != null && pendingExplosions.isNotEmpty) {
      final exploded = _processBurnExplosions(
        queue: pendingExplosions,
        allTargets: allTargets,
        espirito: espirito,
      );
      if (exploded.isNotEmpty) {
        triggeredEffects.add('espiritoArdente');
        for (final hit in exploded) {
          chainHits.add((targetId: hit.targetId, damage: hit.damage));
        }
      }
    }

    return HitResult(
      damage: damage,
      isCrit: isCrit,
      isWallSlam: false,
      guardBlocked: guardBlocked,
      guardBroken: guardBroken,
      killed: killed,
      triggeredEffects: triggeredEffects,
      chainHits: chainHits,
    );
  }

  /// Resolves a *Kihap* (Onda de Ki) projectile hitting [target], applying the
  /// `4.0s` Ki Mark (`+25%` melee damage) plus Ki-slot Boons (*Kihap Tempestuoso*
  /// and *Onda de Lótus*) when [triggerBoonAoE] is `true`.
  HitResult resolveKiHit({
    required CombatTarget target,
    required List<CombatTarget> allTargets,
    required MetaProgress meta,
    required List<EquippedBoon> boons,
    required Random rng,
    bool triggerBoonAoE = true,
    HeroBuildStats? buildStats,
  }) {
    final stats = buildStats ?? ConstellationStatsResolver.resolve(meta);
    final triggeredEffects = <String>[];
    final chainHits = <({String targetId, int damage})>[];
    final pendingExplosions = Queue<CombatTarget>();

    var rawDamage =
        baseKiDamage * stats.damageMultiplier * stats.kiDamageMultiplier;

    // Evaluate Postura Inabalável before applying the fresh Ki Mark so an
    // unmarked target is not self-buffed on the marking cast.
    final postura = _findBoon(boons, BoonId.posturaInabalavel);
    if (postura != null && target.status.hasControlOrMark) {
      rawDamage *= 1.0 + posturaDamageBonus * postura.powerScale;
      triggeredEffects.add('posturaInabalavel');
    }

    final isCrit = _rollCrit(stats, rng);
    if (isCrit) {
      rawDamage *= GameConstants.critMultiplier;
      triggeredEffects.add('crit');
    }

    final damage = max(1, rawDamage.round());
    final killed = _applyDamage(target, damage);

    target.status.applyKiMark(GameConstants.kiMarkDuration);
    triggeredEffects.add('kiMarkApplied');

    if (triggerBoonAoE) {
      final kihap = _findBoon(boons, BoonId.kihapTempestuoso);
      if (kihap != null) {
        final bounces = _collectChainTargets(
          origin: target.position,
          allTargets: allTargets,
          excludedIds: {target.id},
          range: kihapBounceRange,
          maxCount: kihapExtraBounces,
        );
        if (bounces.isNotEmpty) {
          triggeredEffects.add('kihapTempestuoso');
          final bounceDamage = max(
            1,
            (baseKiDamage *
                    stats.damageMultiplier *
                    stats.kiDamageMultiplier *
                    kihap.powerScale)
                .round(),
          );
          for (final bounced in bounces) {
            final bounceKilled = _applyDamage(bounced, bounceDamage);
            bounced.status.applyKiMark(GameConstants.kiMarkDuration);
            chainHits.add((targetId: bounced.id, damage: bounceDamage));
            if (bounceKilled && bounced.status.isBurning) {
              pendingExplosions.add(bounced);
            }
          }
        }
      }

      final lotus = _findBoon(boons, BoonId.ondaDeLotus);
      if (lotus != null) {
        final chillDuration = ondaDeLotusChillDuration * lotus.powerScale;
        target.status.applyChill(chillDuration);
        triggeredEffects.add('ondaDeLotus');

        final radiusSq = ondaDeLotusRadius * ondaDeLotusRadius;
        final splashDamage = max(
          1,
          (ondaDeLotusSplashDamage * lotus.powerScale).round(),
        );
        for (final other in allTargets) {
          if (other.id == target.id || other.hp <= 0) continue;
          if (other.position.distanceToSquared(target.position) > radiusSq) {
            continue;
          }
          other.status.applyChill(chillDuration);
          final splashKilled = _applyDamage(other, splashDamage);
          chainHits.add((targetId: other.id, damage: splashDamage));
          if (splashKilled && other.status.isBurning) {
            pendingExplosions.add(other);
          }
        }
      }
    }

    if (killed && target.status.isBurning) {
      pendingExplosions.add(target);
    }

    final espirito = _findBoon(boons, BoonId.espiritoArdente);
    if (espirito != null && pendingExplosions.isNotEmpty) {
      final exploded = _processBurnExplosions(
        queue: pendingExplosions,
        allTargets: allTargets,
        espirito: espirito,
      );
      if (exploded.isNotEmpty) {
        triggeredEffects.add('espiritoArdente');
        for (final hit in exploded) {
          chainHits.add((targetId: hit.targetId, damage: hit.damage));
        }
      }
    }

    return HitResult(
      damage: damage,
      isCrit: isCrit,
      isWallSlam: false,
      guardBlocked: false,
      guardBroken: false,
      killed: killed,
      triggeredEffects: triggeredEffects,
      chainHits: chainHits,
    );
  }

  /// Pushes [target] through [ArenaGeometry.resolveCircleMove] and applies
  /// Wall-Slam bonus damage (`+15` base, `+30` scaled extra with Gon
  /// *Força da Rocha* = `+45` at Common Lv 1) on wall or pillar impact.
  ({bool wallSlammed, int wallSlamDamage}) applyKnockbackAndWallSlam({
    required CombatTarget target,
    required Vector2 pushDelta,
    required ArenaBounds arena,
    required List<EquippedBoon> boons,
  }) {
    if (pushDelta.length2 <= 1e-6) {
      return (wallSlammed: false, wallSlamDamage: 0);
    }

    final forca = _findBoon(boons, BoonId.forcaDaRocha);
    final effectiveDelta = forca != null
        ? pushDelta * forcaDaRochaKnockbackMultiplier
        : pushDelta;

    final resolution = ArenaGeometry.resolveCircleMove(
      from: target.position,
      delta: effectiveDelta,
      radius: target.radius,
      bounds: arena,
    );
    target.position = resolution.position.clone();

    if (!resolution.hitWall) {
      return (wallSlammed: false, wallSlamDamage: 0);
    }

    final extraBonus = forca != null
        ? (forcaDaRochaExtraWallSlam * forca.powerScale).round()
        : 0;
    final wallSlamDamage = GameConstants.wallSlamBaseBonus + extraBonus;
    _applyDamage(target, wallSlamDamage);
    return (wallSlammed: true, wallSlamDamage: wallSlamDamage);
  }

  /// Advances shield-break timers and status effect durations on all living
  /// [targets], ticks accumulated Burn DoT, and resolves *Espírito Ardente*
  /// explosions (including chain explosions).
  List<({String targetId, int damage, bool killed, bool burnExplosion})>
  tickStatusEffects(
    double dt,
    List<CombatTarget> targets,
    List<EquippedBoon> boons,
  ) {
    if (!dt.isFinite || dt <= 0.0) return const [];

    final espirito = _findBoon(boons, BoonId.espiritoArdente);
    final results =
        <({String targetId, int damage, bool killed, bool burnExplosion})>[];
    final pendingExplosions = Queue<CombatTarget>();

    for (final target in targets) {
      if (target.hp <= 0) continue;

      target.shieldBrokenTimer = max(0.0, target.shieldBrokenTimer - dt);

      final status = target.status;
      status.chillTimer = max(0.0, status.chillTimer - dt);
      status.freezeTimer = max(0.0, status.freezeTimer - dt);
      status.stunTimer = max(0.0, status.stunTimer - dt);
      status.kiMarkTimer = max(0.0, status.kiMarkTimer - dt);

      final wasBurning = status.burnTimer > 0.0;
      if (wasBurning && status.burnDps > 0.0) {
        final effectiveDt = min(dt, status.burnTimer);
        status.burnTimer = max(0.0, status.burnTimer - dt);
        status.burnDamageCarry += effectiveDt * status.burnDps;

        var burnDamage = status.burnDamageCarry.floor();
        status.burnDamageCarry -= burnDamage;
        if (status.burnTimer == 0.0) {
          if (status.burnDamageCarry >= 0.5) {
            burnDamage += 1;
          }
          status.burnDamageCarry = 0.0;
          status.burnDps = 0.0;
        }

        if (burnDamage > 0) {
          final killed = _applyDamage(target, burnDamage);
          final burnExplosion = killed && espirito != null;
          if (burnExplosion) {
            pendingExplosions.add(target);
          }
          results.add((
            targetId: target.id,
            damage: burnDamage,
            killed: killed,
            burnExplosion: burnExplosion,
          ));
        }
      } else if (wasBurning) {
        status.burnTimer = max(0.0, status.burnTimer - dt);
        if (status.burnTimer == 0.0) {
          status.burnDamageCarry = 0.0;
          status.burnDps = 0.0;
        }
      }
    }

    if (espirito != null && pendingExplosions.isNotEmpty) {
      final exploded = _processBurnExplosions(
        queue: pendingExplosions,
        allTargets: targets,
        espirito: espirito,
      );
      results.addAll(exploded);
    }

    return results;
  }

  /// Advances active Dash [HazardZone]s, removing expired zones and applying
  /// Burn (*Rastro Incandescente*) or Chill (*Fluxo Sereno*) to targets inside.
  void tickHazardZones(
    double dt,
    List<HazardZone> zones,
    List<CombatTarget> targets,
  ) {
    if (!dt.isFinite || dt <= 0.0) return;

    for (var i = zones.length - 1; i >= 0; i--) {
      final zone = zones[i];
      zone.remainingTime = max(0.0, zone.remainingTime - dt);

      for (final target in targets) {
        if (target.hp <= 0) continue;
        final combined = zone.radius + max(0.0, target.radius);
        if (target.position.distanceToSquared(zone.position) >
            combined * combined) {
          continue;
        }
        switch (zone.kind) {
          case HazardKind.ember:
            target.status.applyBurn(
              duration: zone.statusDuration,
              dps: zone.damagePerSecond,
            );
          case HazardKind.frost:
            target.status.applyChill(zone.statusDuration);
        }
      }

      if (zone.isExpired) {
        zones.removeAt(i);
      }
    }
  }

  /// Applies combined `buildStats.damageReduction` + Gon *Postura Inabalável*
  /// (`-15%`), hard-capped at `0.60`, then absorbs remaining damage against
  /// [currentShield].
  ({int shieldAbsorbed, int hpDamage}) computePlayerDamageTaken({
    required int rawDamage,
    required int currentShield,
    required List<EquippedBoon> boons,
    MetaProgress? meta,
    HeroBuildStats? buildStats,
  }) {
    if (rawDamage <= 0) {
      return (shieldAbsorbed: 0, hpDamage: 0);
    }

    final stats =
        buildStats ??
        (meta != null
            ? ConstellationStatsResolver.resolve(meta)
            : HeroBuildStats.baseline);
    final hasPostura = _findBoon(boons, BoonId.posturaInabalavel) != null;
    final totalReduction =
        (stats.damageReduction + (hasPostura ? posturaIncomingReduction : 0.0))
            .clamp(0.0, GameConstants.maxDamageReduction);
    final reduced = totalReduction > 0.0
        ? max(1, (rawDamage * (1.0 - totalReduction)).round())
        : rawDamage;
    final safeShield = max(0, currentShield);
    final shieldAbsorbed = min(safeShield, reduced);
    final hpDamage = reduced - shieldAbsorbed;
    return (shieldAbsorbed: shieldAbsorbed, hpDamage: hpDamage);
  }

  /// Triggers Dash-slot Boon effects at the start of a dash (*Passo do Trovão*,
  /// *Rastro Incandescente*, *Fluxo Sereno*, and *Muralha de Jade* with dynamic
  /// startingShield-aware ceiling capped globally at `80`).
  DashStartResult onDashStart({
    required Vector2 origin,
    required List<CombatTarget> allTargets,
    required List<EquippedBoon> boons,
    required int currentShield,
    MetaProgress? meta,
    HeroBuildStats? buildStats,
  }) {
    final lightningHits = <({String targetId, int damage, bool killed})>[];
    final spawnedHazards = <HazardZone>[];
    final triggeredEffects = <String>[];
    final pendingExplosions = Queue<CombatTarget>();

    // Geon: Passo do Trovão.
    final trovao = _findBoon(boons, BoonId.passoDoTrovao);
    if (trovao != null) {
      final radiusSq = passoDoTrovaoRadius * passoDoTrovaoRadius;
      final boltDamage = max(
        1,
        (passoDoTrovaoBaseDamage * trovao.powerScale).round(),
      );
      var struckAny = false;
      for (final target in allTargets) {
        if (target.hp <= 0) continue;
        if (target.position.distanceToSquared(origin) > radiusSq) continue;
        struckAny = true;
        final killed = _applyDamage(target, boltDamage);
        lightningHits.add((
          targetId: target.id,
          damage: boltDamage,
          killed: killed,
        ));
        if (killed && target.status.isBurning) {
          pendingExplosions.add(target);
        }
      }
      if (struckAny) {
        triggeredEffects.add('passoDoTrovao');
      }
    }

    // Ri: Rastro Incandescente.
    final rastro = _findBoon(boons, BoonId.rastroIncandescente);
    if (rastro != null) {
      spawnedHazards.add(
        HazardZone(
          kind: HazardKind.ember,
          position: origin,
          radius: emberHazardRadius,
          remainingTime: emberHazardLifetime,
          damagePerSecond: emberHazardDps * rastro.powerScale,
          statusDuration: emberHazardLifetime,
        ),
      );
      triggeredEffects.add('rastroIncandescente');
    }

    // Gam: Fluxo Sereno frost wake.
    final fluxo = _findBoon(boons, BoonId.fluxoSereno);
    if (fluxo != null) {
      spawnedHazards.add(
        HazardZone(
          kind: HazardKind.frost,
          position: origin,
          radius: frostWakeRadius,
          remainingTime: frostWakeLifetime,
          damagePerSecond: 0.0,
          statusDuration: frostWakeChillDuration * fluxo.powerScale,
        ),
      );
      triggeredEffects.add('fluxoSereno');
    }

    // Gon: Muralha de Jade (15-HP shield, up to 20 granted per room, dynamic ceiling).
    var shieldGranted = 0;
    var newShield = max(0, currentShield);
    final jade = _findBoon(boons, BoonId.muralhaDeJade);
    if (jade != null) {
      final stats =
          buildStats ??
          (meta != null
              ? ConstellationStatsResolver.resolve(meta)
              : HeroBuildStats.baseline);
      final effectiveCap = min(
        GameConstants.maxTotalShieldCap,
        max(jadeShieldCap, stats.startingShield + jadeShieldCap),
      );
      final rawGrant = (jadeShieldBaseGrant * jade.powerScale).round();
      final roomRemaining = max(0, jadeShieldCap - _roomJadeShieldGranted);
      final capRemaining = max(0, effectiveCap - newShield);
      shieldGranted = min(rawGrant, min(roomRemaining, capRemaining));
      if (shieldGranted > 0) {
        newShield += shieldGranted;
        _roomJadeShieldGranted += shieldGranted;
        triggeredEffects.add('muralhaDeJade');
      }
    }

    final espirito = _findBoon(boons, BoonId.espiritoArdente);
    if (espirito != null && pendingExplosions.isNotEmpty) {
      final exploded = _processBurnExplosions(
        queue: pendingExplosions,
        allTargets: allTargets,
        espirito: espirito,
      );
      if (exploded.isNotEmpty) {
        triggeredEffects.add('espiritoArdente');
        for (final hit in exploded) {
          lightningHits.add((
            targetId: hit.targetId,
            damage: hit.damage,
            killed: hit.killed,
          ));
        }
      }
    }

    return DashStartResult(
      shieldGranted: shieldGranted,
      newShield: newShield,
      lightningHits: lightningHits,
      spawnedHazards: spawnedHazards,
      triggeredEffects: triggeredEffects,
    );
  }

  /// Triggers *Fluxo Sereno* on Perfect Dodge (*Pihagi*): heals `8` HP (scaled)
  /// and freezes [attacker] when present.
  PerfectDodgeResult onPerfectDodge({
    CombatTarget? attacker,
    required List<EquippedBoon> boons,
  }) {
    final fluxo = _findBoon(boons, BoonId.fluxoSereno);
    if (fluxo == null) {
      return const PerfectDodgeResult(healedHp: 0, frozeAttacker: false);
    }

    final healedHp = (fluxoSerenoBaseHeal * fluxo.powerScale).round();
    final freezeDuration = fluxoSerenoBaseFreezeDuration * fluxo.powerScale;
    var frozeAttacker = false;
    if (attacker != null && attacker.hp > 0) {
      attacker.status.applyFreeze(freezeDuration);
      frozeAttacker = true;
    }

    return PerfectDodgeResult(
      healedHp: healedHp,
      frozeAttacker: frozeAttacker,
      freezeDuration: frozeAttacker ? freezeDuration : 0.0,
      triggeredEffects: const ['fluxoSereno'],
    );
  }

  /// Applies room-clear Boon rewards (*Fonte da Montanha* healing & max HP
  /// multiplier) and resets *Muralha de Jade*'s per-room shield allowance.
  RoomClearResult onRoomClear({required List<EquippedBoon> boons}) {
    resetRoomState();
    final triggeredEffects = <String>[];
    final hasJade = _findBoon(boons, BoonId.muralhaDeJade) != null;

    var healedHp = 0;
    var maxHpBonusMultiplier = 1.0;
    final fonte = _findBoon(boons, BoonId.fonteDaMontanha);
    if (fonte != null) {
      healedHp = (fonteDaMontanhaBaseHeal * fonte.powerScale).round();
      maxHpBonusMultiplier = fonteDaMontanhaMaxHpMultiplier;
      triggeredEffects.add('fonteDaMontanha');
    }

    return RoomClearResult(
      healedHp: healedHp,
      shieldAllowanceReset: hasJade,
      maxHpBonusMultiplier: maxHpBonusMultiplier,
      triggeredEffects: triggeredEffects,
    );
  }

  List<({String targetId, int damage, bool killed, bool burnExplosion})>
  _processBurnExplosions({
    required Queue<CombatTarget> queue,
    required List<CombatTarget> allTargets,
    required EquippedBoon espirito,
  }) {
    final results =
        <({String targetId, int damage, bool killed, bool burnExplosion})>[];
    final explodedIds = <String>{};
    final radiusSq = burnExplosionRadius * burnExplosionRadius;
    final explosionDamage = max(
      1,
      (burnExplosionBaseDamage * espirito.powerScale).round(),
    );

    while (queue.isNotEmpty) {
      final source = queue.removeFirst();
      if (!explodedIds.add(source.id)) continue;

      for (final other in allTargets) {
        if (other.id == source.id || other.hp <= 0) continue;
        if (other.position.distanceToSquared(source.position) > radiusSq) {
          continue;
        }
        final wasBurning = other.status.isBurning;
        final killed = _applyDamage(other, explosionDamage);
        final chainExplodes = killed && wasBurning;
        if (chainExplodes) {
          queue.add(other);
        }
        results.add((
          targetId: other.id,
          damage: explosionDamage,
          killed: killed,
          burnExplosion: chainExplodes,
        ));
      }
    }

    return results;
  }

  static List<CombatTarget> _collectChainTargets({
    required Vector2 origin,
    required List<CombatTarget> allTargets,
    required Set<String> excludedIds,
    required double range,
    required int maxCount,
  }) {
    final visited = Set<String>.from(excludedIds);
    final chain = <CombatTarget>[];
    var currentPos = origin;
    final rangeSq = range * range;

    for (var hop = 0; hop < maxCount; hop++) {
      CombatTarget? nearest;
      var bestDistSq = double.infinity;

      for (final candidate in allTargets) {
        if (candidate.hp <= 0 || visited.contains(candidate.id)) continue;
        final distSq = candidate.position.distanceToSquared(currentPos);
        if (distSq <= rangeSq && distSq < bestDistSq) {
          bestDistSq = distSq;
          nearest = candidate;
        }
      }

      if (nearest == null) break;
      visited.add(nearest.id);
      chain.add(nearest);
      currentPos = nearest.position;
    }

    return chain;
  }

  static bool _isFrontalHit(AttackSwingEvent swing, CombatTarget target) {
    final targetFacing = target.facing.length2 > 1e-8
        ? target.facing.normalized()
        : Vector2(-1.0, 0.0);
    final toAttacker = swing.origin - target.position;
    final approachDir = toAttacker.length2 > 1e-8
        ? toAttacker.normalized()
        : (swing.direction.length2 > 1e-8
              ? -swing.direction.normalized()
              : Vector2.zero());
    return approachDir.dot(targetFacing) > frontalShieldDotThreshold;
  }

  static bool _rollCrit(HeroBuildStats stats, Random rng) {
    final critChance = stats.critChance;
    return critChance > 0.0 && rng.nextDouble() < critChance;
  }

  static bool _applyDamage(CombatTarget target, int damage) {
    if (damage <= 0 || target.hp <= 0) return false;
    if (target.isDummy) {
      target.hp = max(1, target.hp - damage);
      return false;
    }
    target.hp = max(0, target.hp - damage);
    return target.hp == 0;
  }

  /// Trigram owning the most [boons]; ties resolve to the earliest-owned
  /// boon among the leading Trigrams. `null` when no boons are owned.
  static Trigram? dominantTrigram(List<EquippedBoon> boons) {
    if (boons.isEmpty) return null;
    final counts = <Trigram, int>{};
    for (final b in boons) {
      counts.update(b.definition.trigram, (v) => v + 1, ifAbsent: () => 1);
    }
    final best = counts.values.reduce(max);
    return boons
        .map((b) => b.definition.trigram)
        .firstWhere((t) => counts[t] == best);
  }

  static bool _isKickAction(FighterAction action) =>
      action == FighterAction.kick1 ||
      action == FighterAction.kick2 ||
      action == FighterAction.kick3 ||
      action == FighterAction.dashKick;

  static EquippedBoon? _findBoon(List<EquippedBoon> boons, BoonId id) {
    for (final boon in boons) {
      if (boon.id == id) return boon;
    }
    return null;
  }
}
