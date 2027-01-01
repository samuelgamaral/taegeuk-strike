import 'dart:math';

import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/core/constants.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/models/boon.dart';
import 'package:taegeuk_strike/models/constellation_catalog.dart';
import 'package:taegeuk_strike/models/constellation_tree.dart';
import 'package:taegeuk_strike/models/hero_build.dart';
import 'package:taegeuk_strike/models/run_state.dart';
import 'package:taegeuk_strike/simulation/arena_geometry.dart';
import 'package:taegeuk_strike/simulation/combat_engine.dart';
import 'package:taegeuk_strike/simulation/movement_controller.dart';

class _FixedRandom implements Random {
  _FixedRandom(this.value);

  final double value;

  @override
  bool nextBool() => value >= 0.5;

  @override
  double nextDouble() => value;

  @override
  int nextInt(int max) => (value * max).floor().clamp(0, max - 1);
}

AttackSwingEvent _swing({
  FighterAction action = FighterAction.kick1,
  Vector2? origin,
  Vector2? direction,
  double range = 48.0,
  double arcRadians = pi * 0.5,
  double damageScale = 1.0,
  double knockback = 120.0,
  bool breaksGuard = false,
  bool isDashKick = false,
  bool isCounterEmpowered = false,
}) {
  return AttackSwingEvent(
    action: action,
    origin: origin ?? Vector2(0, 0),
    direction: direction ?? Vector2(1, 0),
    range: range,
    arcRadians: arcRadians,
    damageScale: damageScale,
    knockback: knockback,
    breaksGuard: breaksGuard,
    isDashKick: isDashKick,
    isCounterEmpowered: isCounterEmpowered,
  );
}

MetaProgress _metaWithBelt(BeltRank belt) {
  return MetaProgress(
    unlockedNodeIds: {for (var i = 0; i <= belt.minTotalRanks; i++) i},
  );
}

MetaProgress _metaWithClass(HeroClassId classId) {
  final nodeId = ConstellationTree.instance.classNodeId(classId);
  return MetaProgress(
    unlockedNodeIds: {0, ?nodeId},
    loadout: HeroLoadout(activeClassId: classId),
  );
}

late CombatTarget _lastFuryTarget;

void main() {
  late CombatEngine engine;
  late ArenaBounds arena;

  setUp(() {
    engine = CombatEngine();
    arena = ArenaLayouts.forBiome(Biome.hanokCourtyard);
  });

  group('StatusEffects', () {
    test('reports active flags and speedMultiplier accurately', () {
      final status = StatusEffects();
      expect(status.isBurning, isFalse);
      expect(status.isChilled, isFalse);
      expect(status.isFrozen, isFalse);
      expect(status.isStunned, isFalse);
      expect(status.isMarked, isFalse);
      expect(status.speedMultiplier, 1.0);

      status.chillTimer = 2.0;
      expect(status.isChilled, isTrue);
      expect(status.speedMultiplier, 0.7);

      status.freezeTimer = 1.0;
      expect(status.isFrozen, isTrue);
      expect(status.speedMultiplier, 0.0);

      status.freezeTimer = 0.0;
      status.stunTimer = 0.5;
      expect(status.isStunned, isTrue);
      expect(status.speedMultiplier, 0.0);

      status.stunTimer = 0.0;
      status.chillTimer = 0.0;
      status.burnTimer = 2.0;
      status.burnDps = 8.0;
      status.kiMarkTimer = GameConstants.kiMarkDuration;
      expect(status.isBurning, isTrue);
      expect(status.isMarked, isTrue);
      expect(status.speedMultiplier, 1.0);
    });
  });

  group('Core damage pipeline', () {
    test(
      'Ki hit marks target for 4.0s and Ki Mark boosts melee damage by +25%',
      () {
        final meta = MetaProgress.initial();
        final unmarked = CombatTarget(
          id: 'e1',
          position: Vector2(30, 0),
          hp: 200,
        );
        final marked = CombatTarget(
          id: 'e2',
          position: Vector2(30, 0),
          hp: 200,
        );

        final kiResult = engine.resolveKiHit(
          target: marked,
          allTargets: [marked],
          meta: meta,
          boons: const [],
          rng: _FixedRandom(0.99),
        );
        expect(kiResult.damage, 20);
        expect(marked.status.isMarked, isTrue);
        expect(
          marked.status.kiMarkTimer,
          closeTo(GameConstants.kiMarkDuration, 1e-6),
        );

        final normalHit = engine.resolveMeleeHit(
          swing: _swing(),
          target: unmarked,
          allTargets: [unmarked],
          meta: meta,
          boons: const [],
          rng: _FixedRandom(0.99),
        );
        final markedHit = engine.resolveMeleeHit(
          swing: _swing(),
          target: marked,
          allTargets: [marked],
          meta: meta,
          boons: const [],
          rng: _FixedRandom(0.99),
        );

        expect(normalHit.damage, 18);
        expect(markedHit.damage, (18 * 1.25).round());
        expect(markedHit.triggeredEffects, contains('kiMark'));
      },
    );

    test(
      'Counter-Attack uses AttackSwingEvent.damageScale without double 1.5x',
      () {
        final meta = MetaProgress.initial();
        final kickTarget = CombatTarget(
          id: 't1',
          position: Vector2(30, 0),
          hp: 200,
        );
        final dashTarget = CombatTarget(
          id: 't2',
          position: Vector2(30, 0),
          hp: 200,
        );

        // Task 3 MovementController already multiplies damageScale by 1.5x when
        // isCounterEmpowered == true (kick1 = 1.5, dashKick = 1.25 * 1.5 = 1.875).
        final kickCounter = engine.resolveMeleeHit(
          swing: _swing(
            action: FighterAction.kick1,
            damageScale: 1.5,
            isCounterEmpowered: true,
          ),
          target: kickTarget,
          allTargets: [kickTarget],
          meta: meta,
          boons: const [],
          rng: _FixedRandom(0.99),
        );
        final dashKickCounter = engine.resolveMeleeHit(
          swing: _swing(
            action: FighterAction.dashKick,
            damageScale: 1.875,
            isDashKick: true,
            isCounterEmpowered: true,
          ),
          target: dashTarget,
          allTargets: [dashTarget],
          meta: meta,
          boons: const [],
          rng: _FixedRandom(0.99),
        );

        // If 1.5x were double-applied these would be 41 and 51.
        expect(kickCounter.damage, 27);
        expect(kickCounter.triggeredEffects, contains('counterAttack'));
        expect(dashKickCounter.damage, 34);
        expect(dashKickCounter.triggeredEffects, contains('counterAttack'));
      },
    );

    test('Critical Hit applies 1.5x according to BeltRank critChance', () {
      final whiteMeta = _metaWithBelt(BeltRank.white);
      final redMeta = _metaWithBelt(BeltRank.red);
      final blackMeta = _metaWithBelt(BeltRank.black);

      final whiteStats = ConstellationStatsResolver.resolve(whiteMeta);
      final redStats = ConstellationStatsResolver.resolve(redMeta);
      final blackStats = ConstellationStatsResolver.resolve(blackMeta);
      expect(whiteMeta.beltRank, BeltRank.white);
      expect(redMeta.beltRank, BeltRank.red);
      expect(blackMeta.beltRank, BeltRank.black);

      final tWhite = CombatTarget(id: 'w', position: Vector2(20, 0), hp: 200);
      final tRed = CombatTarget(id: 'r', position: Vector2(20, 0), hp: 200);
      final tRedMiss = CombatTarget(
        id: 'rm',
        position: Vector2(20, 0),
        hp: 200,
      );
      final tBlack = CombatTarget(id: 'b', position: Vector2(20, 0), hp: 200);

      final whiteHit = engine.resolveMeleeHit(
        swing: _swing(),
        target: tWhite,
        allTargets: [tWhite],
        meta: whiteMeta,
        boons: const [],
        rng: _FixedRandom(0.0),
        buildStats: const HeroBuildStats(critChance: 0.0),
      );
      final redCrit = engine.resolveMeleeHit(
        swing: _swing(),
        target: tRed,
        allTargets: [tRed],
        meta: redMeta,
        boons: const [],
        rng: _FixedRandom(0.05),
        buildStats: HeroBuildStats(critChance: BeltRank.red.critChance),
      );
      final redMiss = engine.resolveMeleeHit(
        swing: _swing(),
        target: tRedMiss,
        allTargets: [tRedMiss],
        meta: redMeta,
        boons: const [],
        rng: _FixedRandom(0.15),
        buildStats: HeroBuildStats(critChance: BeltRank.red.critChance),
      );
      final blackCrit = engine.resolveMeleeHit(
        swing: _swing(),
        target: tBlack,
        allTargets: [tBlack],
        meta: blackMeta,
        boons: const [],
        rng: _FixedRandom(0.15),
        buildStats: HeroBuildStats(
          critChance: BeltRank.black.critChance,
          damageMultiplier: 1.3,
        ),
      );

      expect(whiteStats.critChance, closeTo(0.0, 1e-6));
      expect(redStats.critChance, greaterThanOrEqualTo(BeltRank.red.critChance));
      expect(
        blackStats.critChance,
        greaterThanOrEqualTo(BeltRank.black.critChance),
      );
      expect(whiteHit.isCrit, isFalse);
      expect(whiteHit.damage, 18);
      expect(redCrit.isCrit, isTrue);
      expect(redCrit.damage, 27);
      expect(redMiss.isCrit, isFalse);
      expect(redMiss.damage, 18);
      expect(blackCrit.isCrit, isTrue);
      expect(blackCrit.damage, (18 * 1.3 * 1.5).round());
    });

    test('Monge frontal shield halves frontal light kicks, flanking deals full damage, and breaksGuard shatters shield', () {
      final meta = MetaProgress.initial();

      final frontMonk = CombatTarget(
        id: 'monk1',
        position: Vector2(40, 0),
        facing: Vector2(-1, 0),
        hasFrontalShield: true,
        hp: 200,
      );
      final frontalHit = engine.resolveMeleeHit(
        swing: _swing(origin: Vector2(0, 0), direction: Vector2(1, 0)),
        target: frontMonk,
        allTargets: [frontMonk],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
      );
      expect(frontalHit.guardBlocked, isTrue);
      expect(frontalHit.guardBroken, isFalse);
      expect(frontalHit.damage, 9);

      final flankMonk = CombatTarget(
        id: 'monk2',
        position: Vector2(40, 0),
        facing: Vector2(1, 0), // Looking away from attacker at origin.
        hasFrontalShield: true,
        hp: 200,
      );
      final flankHit = engine.resolveMeleeHit(
        swing: _swing(origin: Vector2(0, 0), direction: Vector2(1, 0)),
        target: flankMonk,
        allTargets: [flankMonk],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
      );
      expect(flankHit.guardBlocked, isFalse);
      expect(flankHit.guardBroken, isFalse);
      expect(flankHit.damage, 18);

      final guardBreakHit = engine.resolveMeleeHit(
        swing: _swing(
          action: FighterAction.special,
          origin: Vector2(0, 0),
          direction: Vector2(1, 0),
          damageScale: 1.8,
          arcRadians: 2 * pi,
          breaksGuard: true,
        ),
        target: frontMonk,
        allTargets: [frontMonk],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
      );
      expect(guardBreakHit.guardBlocked, isFalse);
      expect(guardBreakHit.guardBroken, isTrue);
      expect(guardBreakHit.damage, (18 * 1.8).round());
      expect(frontMonk.shieldBrokenTimer, greaterThan(0.0));

      // Follow-up frontal kick while shield is broken deals full damage.
      final followUp = engine.resolveMeleeHit(
        swing: _swing(origin: Vector2(0, 0), direction: Vector2(1, 0)),
        target: frontMonk,
        allTargets: [frontMonk],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
      );
      expect(followUp.guardBlocked, isFalse);
      expect(followUp.damage, 18);
    });

    test('Training dummy never dies even on lethal hits', () {
      final dummy = CombatTarget(
        id: 'dummy',
        position: Vector2(20, 0),
        hp: 5,
        maxHp: 100,
        isDummy: true,
      );
      final hit = engine.resolveMeleeHit(
        swing: _swing(damageScale: 3.0),
        target: dummy,
        allTargets: [dummy],
        meta: MetaProgress.initial(),
        boons: const [],
        rng: _FixedRandom(0.99),
      );
      expect(hit.killed, isFalse);
      expect(dummy.hp, 1);
    });

    test('damageMultiplier scales melee and Ki base damage', () {
      final meta = MetaProgress.initial();
      const stats = HeroBuildStats(damageMultiplier: 1.3);
      final target = CombatTarget(id: 'e', position: Vector2(20, 0), hp: 200);
      final melee = engine.resolveMeleeHit(
        swing: _swing(),
        target: target,
        allTargets: [target],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
        buildStats: stats,
      );
      final ki = engine.resolveKiHit(
        target: target,
        allTargets: [target],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
        buildStats: stats,
      );
      expect(melee.damage, (18 * 1.3).round());
      expect(ki.damage, (20 * 1.3).round());
    });
  });

  group('Wall-Slam and rarity/level scaling', () {
    test('Wall-Slam adds +15 base bonus damage and ignores zero push', () {
      final nearWall = CombatTarget(
        id: 'e1',
        position: Vector2(arena.playableRect.right - 14, arena.center.y),
        radius: 12,
        hp: 100,
      );
      final zeroRes = engine.applyKnockbackAndWallSlam(
        target: nearWall,
        pushDelta: Vector2.zero(),
        arena: arena,
        boons: const [],
      );
      expect(zeroRes.wallSlammed, isFalse);
      expect(zeroRes.wallSlamDamage, 0);

      final slamRes = engine.applyKnockbackAndWallSlam(
        target: nearWall,
        pushDelta: Vector2(40, 0),
        arena: arena,
        boons: const [],
      );
      expect(slamRes.wallSlammed, isTrue);
      expect(slamRes.wallSlamDamage, GameConstants.wallSlamBaseBonus);
      expect(nearWall.hp, 85);
    });

    test(
      'Rarity (1.0 / 1.25 / 1.5) and Pergaminho level (+15%/lvl) scale Boons',
      () {
        const common = EquippedBoon(
          id: BoonId.chamaDoDragao,
          rarity: BoonRarity.common,
          level: 1,
        );
        const rare = EquippedBoon(
          id: BoonId.chamaDoDragao,
          rarity: BoonRarity.rare,
          level: 1,
        );
        const epicLv3 = EquippedBoon(
          id: BoonId.chamaDoDragao,
          rarity: BoonRarity.epic,
          level: 3,
        );

        double dpsFor(EquippedBoon boon) {
          final t = CombatTarget(id: 'e', position: Vector2(20, 0), hp: 200);
          engine.resolveMeleeHit(
            swing: _swing(),
            target: t,
            allTargets: [t],
            meta: MetaProgress.initial(),
            boons: [boon],
            rng: _FixedRandom(0.99),
          );
          return t.status.burnDps;
        }

        final baseDps = dpsFor(common);
        expect(dpsFor(rare), closeTo(baseDps * 1.25, 1e-6));
        expect(dpsFor(epicLv3), closeTo(baseDps * 1.5 * 1.30, 1e-6));
      },
    );
  });

  group('All 16 Trigram Boons', () {
    // ── GEON ────────────────────────────────────────────────────────────────
    test(
      'Geon 1: chuteRelampago chains lightning to nearby enemies on kick',
      () {
        final primary = CombatTarget(
          id: 'p',
          position: Vector2(20, 0),
          hp: 100,
        );
        final near = CombatTarget(id: 'n1', position: Vector2(65, 0), hp: 100);
        final far = CombatTarget(id: 'far', position: Vector2(300, 0), hp: 100);

        final result = engine.resolveMeleeHit(
          swing: _swing(),
          target: primary,
          allTargets: [primary, near, far],
          meta: MetaProgress.initial(),
          boons: const [
            EquippedBoon(id: BoonId.chuteRelampago, rarity: BoonRarity.common),
          ],
          rng: _FixedRandom(0.99),
        );

        expect(result.triggeredEffects, contains('chuteRelampago'));
        expect(result.chainHits.map((h) => h.targetId), contains('n1'));
        expect(result.chainHits.map((h) => h.targetId), isNot(contains('far')));
        expect(near.hp, lessThan(100));
        expect(far.hp, 100);
      },
    );

    test('Geon 2: passoDoTrovao damages enemies near dash origin', () {
      final near = CombatTarget(id: 'n', position: Vector2(30, 0), hp: 100);
      final far = CombatTarget(id: 'f', position: Vector2(200, 0), hp: 100);

      final res = engine.onDashStart(
        origin: Vector2(0, 0),
        allTargets: [near, far],
        boons: const [
          EquippedBoon(id: BoonId.passoDoTrovao, rarity: BoonRarity.common),
        ],
        currentShield: 0,
      );

      expect(res.triggeredEffects, contains('passoDoTrovao'));
      expect(res.lightningHits.map((h) => h.targetId), ['n']);
      expect(near.hp, lessThan(100));
      expect(far.hp, 100);
    });

    test('Geon 3: kihapTempestuoso bounces Ki to +2 additional targets', () {
      final t1 = CombatTarget(id: 't1', position: Vector2(20, 0), hp: 100);
      final t2 = CombatTarget(id: 't2', position: Vector2(70, 0), hp: 100);
      final t3 = CombatTarget(id: 't3', position: Vector2(130, 0), hp: 100);
      final t4 = CombatTarget(id: 't4', position: Vector2(180, 0), hp: 100);

      final res = engine.resolveKiHit(
        target: t1,
        allTargets: [t1, t2, t3, t4],
        meta: MetaProgress.initial(),
        boons: const [
          EquippedBoon(id: BoonId.kihapTempestuoso, rarity: BoonRarity.common),
        ],
        rng: _FixedRandom(0.99),
      );

      expect(res.triggeredEffects, contains('kihapTempestuoso'));
      expect(res.chainHits.length, 2);
      expect(res.chainHits.map((h) => h.targetId).toSet(), {'t2', 't3'});
      expect(t2.status.isMarked, isTrue);
      expect(t3.status.isMarked, isTrue);
      expect(t4.hp, 100);
    });

    test('Geon 4: ventoCeleste synergy matches MovementController (+1 dash, +15% speed)', () {
      const boons = [
        EquippedBoon(id: BoonId.ventoCeleste, rarity: BoonRarity.common),
      ];
      final baseCtrl = MovementController();
      final windCtrl = MovementController(boons: boons);

      expect(CombatEngine.ventoCelesteExtraDashCharges(boons), 1);
      expect(CombatEngine.ventoCelesteSpeedMultiplier(boons), 1.15);
      expect(windCtrl.maxDashCharges, baseCtrl.maxDashCharges + 1);
      expect(windCtrl.moveSpeed, closeTo(baseCtrl.moveSpeed * 1.15, 1e-6));
    });

    // ── RI ──────────────────────────────────────────────────────────────────
    test('Ri 1: chamaDoDragao inflicts Burn DoT and ticks accurately across 60 FPS dt', () {
      final target = CombatTarget(id: 'b', position: Vector2(20, 0), hp: 200);
      final hit = engine.resolveMeleeHit(
        swing: _swing(),
        target: target,
        allTargets: [target],
        meta: MetaProgress.initial(),
        boons: const [
          EquippedBoon(id: BoonId.chamaDoDragao, rarity: BoonRarity.common),
        ],
        rng: _FixedRandom(0.99),
      );

      expect(hit.triggeredEffects, contains('chamaDoDragao'));
      expect(target.status.isBurning, isTrue);
      final hpAfterKick = target.hp;

      var totalBurnDamage = 0;
      for (var i = 0; i < 60; i++) {
        final ticks = engine.tickStatusEffects(1.0 / 60.0, [target], const []);
        for (final tick in ticks) {
          totalBurnDamage += tick.damage;
        }
      }
      expect(totalBurnDamage, closeTo(8, 1));
      expect(target.hp, hpAfterKick - totalBurnDamage);
    });

    test('Ri 2: rastroIncandescente spawns burning ember hazard on dash', () {
      final res = engine.onDashStart(
        origin: Vector2(10, 20),
        allTargets: const [],
        boons: const [
          EquippedBoon(
            id: BoonId.rastroIncandescente,
            rarity: BoonRarity.common,
          ),
        ],
        currentShield: 0,
      );

      expect(res.triggeredEffects, contains('rastroIncandescente'));
      expect(res.spawnedHazards, hasLength(1));
      final ember = res.spawnedHazards.first;
      expect(ember.kind, HazardKind.ember);

      final pursuer = CombatTarget(id: 'p', position: Vector2(15, 20), hp: 100);
      final zones = [ember];
      engine.tickHazardZones(0.1, zones, [pursuer]);
      expect(pursuer.status.isBurning, isTrue);
      expect(pursuer.status.burnDps, greaterThan(0));
    });

    test(
      'Ri 3: tornadoSolar triggers AoE fire blast applying Burn on Special',
      () {
        final primary = CombatTarget(
          id: 'p',
          position: Vector2(30, 0),
          hp: 200,
        );
        final nearby = CombatTarget(
          id: 'n',
          position: Vector2(-35, 0),
          hp: 200,
        );
        final far = CombatTarget(id: 'f', position: Vector2(200, 0), hp: 200);

        final hit = engine.resolveMeleeHit(
          swing: _swing(
            action: FighterAction.special,
            origin: Vector2(0, 0),
            range: 56.0,
            arcRadians: 2 * pi,
            damageScale: 1.8,
            breaksGuard: true,
          ),
          target: primary,
          allTargets: [primary, nearby, far],
          meta: MetaProgress.initial(),
          boons: const [
            EquippedBoon(id: BoonId.tornadoSolar, rarity: BoonRarity.common),
          ],
          rng: _FixedRandom(0.99),
        );

        expect(hit.triggeredEffects, contains('tornadoSolar'));
        expect(primary.status.isBurning, isTrue);
        expect(nearby.status.isBurning, isTrue);
        expect(nearby.hp, lessThan(200));
        expect(hit.chainHits.map((h) => h.targetId), contains('n'));
        expect(far.status.isBurning, isFalse);
        expect(far.hp, 200);
      },
    );

    test('Ri 3/4: multi-target Special applies tornadoSolar splash once while still firing espiritoArdente on later hits', () {
      final t1 = CombatTarget(id: 't1', position: Vector2(30, 0), hp: 200);
      final t2 = CombatTarget(
        id: 't2',
        position: Vector2(35, 0),
        hp: 40,
        status: StatusEffects(burnTimer: 2.0, burnDps: 8.0),
      );
      final t3 = CombatTarget(id: 't3', position: Vector2(-10, 0), hp: 200);
      final all = [t1, t2, t3];
      final specialSwing = _swing(
        action: FighterAction.special,
        origin: Vector2(0, 0),
        range: 56.0,
        arcRadians: 2 * pi,
        damageScale: 1.8,
        breaksGuard: true,
      );
      const boons = [
        EquippedBoon(id: BoonId.tornadoSolar, rarity: BoonRarity.common),
        EquippedBoon(id: BoonId.espiritoArdente, rarity: BoonRarity.common),
      ];

      // Hit 1 triggers Tornado Solar splash once on t2 and t3 (12 dmg each).
      final hit1 = engine.resolveMeleeHit(
        swing: specialSwing,
        target: t1,
        allTargets: all,
        meta: MetaProgress.initial(),
        boons: boons,
        rng: _FixedRandom(0.99),
        triggerSpecialAoE: true,
      );
      expect(hit1.damage, 32);
      expect(hit1.chainHits, [
        (targetId: 't2', damage: 12),
        (targetId: 't3', damage: 12),
      ]);
      expect(t1.hp, 168);
      expect(t2.hp, 28);
      expect(t3.hp, 188);

      // Hit 2 disables radial Tornado Solar splash, but passes full allTargets
      // so killing burning t2 still triggers Espírito Ardente (24 dmg to t1, t3).
      final hit2 = engine.resolveMeleeHit(
        swing: specialSwing,
        target: t2,
        allTargets: all,
        meta: MetaProgress.initial(),
        boons: boons,
        rng: _FixedRandom(0.99),
        triggerSpecialAoE: false,
      );
      expect(hit2.killed, isTrue);
      expect(hit2.triggeredEffects, contains('espiritoArdente'));
      expect(hit2.chainHits, [
        (targetId: 't1', damage: 24),
        (targetId: 't3', damage: 24),
      ]);
      expect(t1.hp, 144);
      expect(t2.hp, 0);
      expect(t3.hp, 164);

      // Hit 3 skips Tornado Solar splash cleanly (no extra 12 dmg to t1).
      final hit3 = engine.resolveMeleeHit(
        swing: specialSwing,
        target: t3,
        allTargets: all,
        meta: MetaProgress.initial(),
        boons: boons,
        rng: _FixedRandom(0.99),
        triggerSpecialAoE: false,
      );
      expect(hit3.damage, 32);
      expect(hit3.chainHits, isEmpty);
      expect(t1.hp, 144);
      expect(t3.hp, 132);
    });

    test('Ri 4: espiritoArdente explodes on burning enemy death (DoT and melee kill)', () {
      const boons = [
        EquippedBoon(id: BoonId.espiritoArdente, rarity: BoonRarity.common),
      ];

      // Case A: Death via Burn DoT in tickStatusEffects.
      final burningVictim = CombatTarget(
        id: 'v1',
        position: Vector2(0, 0),
        hp: 5,
        status: StatusEffects(burnTimer: 2.0, burnDps: 10.0),
      );
      final bystander = CombatTarget(
        id: 'b1',
        position: Vector2(30, 0),
        hp: 100,
      );
      final ticks = engine.tickStatusEffects(1.0, [
        burningVictim,
        bystander,
      ], boons);
      final victimTick = ticks.firstWhere((t) => t.targetId == 'v1');
      expect(victimTick.killed, isTrue);
      expect(victimTick.burnExplosion, isTrue);
      expect(bystander.hp, lessThan(100));

      // Case B: Direct kick kills a burning target.
      final burningVictim2 = CombatTarget(
        id: 'v2',
        position: Vector2(20, 0),
        hp: 10,
        status: StatusEffects(burnTimer: 2.0, burnDps: 8.0),
      );
      final bystander2 = CombatTarget(
        id: 'b2',
        position: Vector2(45, 0),
        hp: 100,
      );
      final hit = engine.resolveMeleeHit(
        swing: _swing(),
        target: burningVictim2,
        allTargets: [burningVictim2, bystander2],
        meta: MetaProgress.initial(),
        boons: boons,
        rng: _FixedRandom(0.99),
      );
      expect(hit.killed, isTrue);
      expect(hit.triggeredEffects, contains('espiritoArdente'));
      expect(hit.chainHits.map((h) => h.targetId), contains('b2'));
      expect(bystander2.hp, lessThan(100));
    });

    // ── GAM ─────────────────────────────────────────────────────────────────
    test(
      'Gam 1: mareGelida chills target and reduces speedMultiplier by 30%',
      () {
        final target = CombatTarget(id: 'c', position: Vector2(20, 0), hp: 100);
        final hit = engine.resolveMeleeHit(
          swing: _swing(),
          target: target,
          allTargets: [target],
          meta: MetaProgress.initial(),
          boons: const [
            EquippedBoon(id: BoonId.mareGelida, rarity: BoonRarity.common),
          ],
          rng: _FixedRandom(0.99),
        );
        expect(hit.triggeredEffects, contains('mareGelida'));
        expect(target.status.isChilled, isTrue);
        expect(target.status.speedMultiplier, 0.7);
      },
    );

    test('Gam 2: fluxoSereno leaves frost wake on dash and heals 8 HP + freezes attacker on Perfect Dodge', () {
      const boons = [
        EquippedBoon(id: BoonId.fluxoSereno, rarity: BoonRarity.common),
      ];

      final dashRes = engine.onDashStart(
        origin: Vector2(0, 0),
        allTargets: const [],
        boons: boons,
        currentShield: 0,
      );
      expect(dashRes.triggeredEffects, contains('fluxoSereno'));
      expect(dashRes.spawnedHazards.first.kind, HazardKind.frost);

      final attacker = CombatTarget(id: 'a', position: Vector2(20, 0), hp: 100);
      final dodgeRes = engine.onPerfectDodge(attacker: attacker, boons: boons);
      expect(dodgeRes.healedHp, 8);
      expect(dodgeRes.frozeAttacker, isTrue);
      expect(attacker.status.isFrozen, isTrue);
      expect(attacker.status.speedMultiplier, 0.0);
    });

    test(
      'Gam 3: ondaDeLotus explodes Ki in frost ring chilling nearby enemies',
      () {
        final primary = CombatTarget(
          id: 'p',
          position: Vector2(20, 0),
          hp: 100,
        );
        final near = CombatTarget(id: 'n', position: Vector2(60, 0), hp: 100);
        final far = CombatTarget(id: 'f', position: Vector2(200, 0), hp: 100);

        final hit = engine.resolveKiHit(
          target: primary,
          allTargets: [primary, near, far],
          meta: MetaProgress.initial(),
          boons: const [
            EquippedBoon(id: BoonId.ondaDeLotus, rarity: BoonRarity.common),
          ],
          rng: _FixedRandom(0.99),
        );

        expect(hit.triggeredEffects, contains('ondaDeLotus'));
        expect(primary.status.isChilled, isTrue);
        expect(near.status.isChilled, isTrue);
        expect(near.hp, lessThan(100));
        expect(far.status.isChilled, isFalse);
      },
    );

    test(
      'Gam 4: fonteDaMontanha heals 12 HP on room clear and boosts max HP +15%',
      () {
        const boons = [
          EquippedBoon(id: BoonId.fonteDaMontanha, rarity: BoonRarity.common),
        ];

        final clear = engine.onRoomClear(boons: boons);
        expect(clear.healedHp, 12);
        expect(clear.maxHpBonusMultiplier, closeTo(1.15, 1e-6));
        expect(clear.triggeredEffects, contains('fonteDaMontanha'));
        expect(
          CombatEngine.computeMaxHp(meta: MetaProgress.initial(), boons: boons),
          115,
        );
      },
    );

    // ── GON ─────────────────────────────────────────────────────────────────
    test(
      'Gon 1: forcaDaRocha boosts knockback +35% and Wall-Slam +30 (+45 total)',
      () {
        const boons = [
          EquippedBoon(id: BoonId.forcaDaRocha, rarity: BoonRarity.common),
        ];

        final openTarget = CombatTarget(
          id: 'open',
          position: arena.center.clone(),
          radius: 12,
          hp: 100,
        );
        final startX = openTarget.position.x;
        final openRes = engine.applyKnockbackAndWallSlam(
          target: openTarget,
          pushDelta: Vector2(40, 0),
          arena: arena,
          boons: boons,
        );
        expect(openRes.wallSlammed, isFalse);
        expect(openTarget.position.x - startX, closeTo(40 * 1.35, 1e-4));

        final wallTarget = CombatTarget(
          id: 'wall',
          position: Vector2(arena.playableRect.right - 14, arena.center.y),
          radius: 12,
          hp: 100,
        );
        final wallRes = engine.applyKnockbackAndWallSlam(
          target: wallTarget,
          pushDelta: Vector2(40, 0),
          arena: arena,
          boons: boons,
        );
        expect(wallRes.wallSlammed, isTrue);
        expect(wallRes.wallSlamDamage, 45);
        expect(wallTarget.hp, 55);
      },
    );

    test('Gon 2: muralhaDeJade grants 15-HP shield capped at 20 per room and refreshes on room clear', () {
      const commonJade = [
        EquippedBoon(id: BoonId.muralhaDeJade, rarity: BoonRarity.common),
      ];
      const epicJade = [
        EquippedBoon(id: BoonId.muralhaDeJade, rarity: BoonRarity.epic),
      ];

      final dash1 = engine.onDashStart(
        origin: Vector2.zero(),
        allTargets: const [],
        boons: commonJade,
        currentShield: 0,
      );
      expect(dash1.shieldGranted, 15);
      expect(dash1.newShield, 15);
      expect(dash1.triggeredEffects, contains('muralhaDeJade'));

      // Second dash tops up to the 20-HP per-room cap.
      final dash2 = engine.onDashStart(
        origin: Vector2.zero(),
        allTargets: const [],
        boons: commonJade,
        currentShield: 15,
      );
      expect(dash2.shieldGranted, 5);
      expect(dash2.newShield, 20);

      // Third dash in same room grants 0 even if shield broke.
      final dash3 = engine.onDashStart(
        origin: Vector2.zero(),
        allTargets: const [],
        boons: commonJade,
        currentShield: 0,
      );
      expect(dash3.shieldGranted, 0);
      expect(dash3.newShield, 0);

      // Room clear resets allowance; Epic still caps at 20.
      final clear = engine.onRoomClear(boons: epicJade);
      expect(clear.shieldAllowanceReset, isTrue);
      final afterClear = engine.onDashStart(
        origin: Vector2.zero(),
        allTargets: const [],
        boons: epicJade,
        currentShield: 0,
      );
      expect(afterClear.shieldGranted, 20);
      expect(afterClear.newShield, 20);
    });

    test('Gon 3: terremotoNaeryo stuns 1.0s and widens Special radius', () {
      const boons = [
        EquippedBoon(id: BoonId.terremotoNaeryo, rarity: BoonRarity.common),
      ];
      final target = CombatTarget(id: 's', position: Vector2(75, 0), hp: 200);
      final specialSwing = _swing(
        action: FighterAction.special,
        range: 56.0,
        arcRadians: 2 * pi,
        damageScale: 1.8,
        breaksGuard: true,
      );

      expect(
        CombatEngine.isTargetInSwingArc(
          swing: specialSwing,
          target: target,
          boons: const [],
        ),
        isFalse, // 75 > 56 + 12 (68)
      );
      expect(
        CombatEngine.isTargetInSwingArc(
          swing: specialSwing,
          target: target,
          boons: boons,
        ),
        isTrue, // 75 <= 56 * 1.35 + 12 (87.6)
      );
      expect(
        CombatEngine.specialRadiusFor(baseRadius: 56.0, boons: boons),
        greaterThan(56.0),
      );
      expect(
        CombatEngine.effectiveSwingRange(swing: specialSwing, boons: boons),
        greaterThan(specialSwing.range),
      );

      final hit = engine.resolveMeleeHit(
        swing: specialSwing,
        target: target,
        allTargets: [target],
        meta: MetaProgress.initial(),
        boons: boons,
        rng: _FixedRandom(0.99),
      );
      expect(hit.triggeredEffects, contains('terremotoNaeryo'));
      expect(target.status.isStunned, isTrue);
      expect(target.status.stunTimer, closeTo(1.0, 1e-6));
      expect(target.status.speedMultiplier, 0.0);
    });

    test('Gon 4: posturaInabalavel deals +30% vs marked/stunned/chilled/frozen and cuts incoming damage by 15%', () {
      const boons = [
        EquippedBoon(id: BoonId.posturaInabalavel, rarity: BoonRarity.common),
      ];
      final meta = MetaProgress.initial();

      final normal = CombatTarget(id: 'n', position: Vector2(20, 0), hp: 200);
      final stunned = CombatTarget(
        id: 'st',
        position: Vector2(20, 0),
        hp: 200,
        status: StatusEffects(stunTimer: 1.0),
      );
      final chilled = CombatTarget(
        id: 'ch',
        position: Vector2(20, 0),
        hp: 200,
        status: StatusEffects(chillTimer: 1.0),
      );
      final frozen = CombatTarget(
        id: 'fr',
        position: Vector2(20, 0),
        hp: 200,
        status: StatusEffects(freezeTimer: 1.0),
      );
      final marked = CombatTarget(
        id: 'mk',
        position: Vector2(20, 0),
        hp: 200,
        status: StatusEffects(kiMarkTimer: 2.0),
      );

      int dmg(CombatTarget t) => engine
          .resolveMeleeHit(
            swing: _swing(),
            target: t,
            allTargets: [t],
            meta: meta,
            boons: boons,
            rng: _FixedRandom(0.99),
          )
          .damage;

      expect(dmg(normal), 18);
      expect(dmg(stunned), (18 * 1.3).round());
      expect(dmg(chilled), (18 * 1.3).round());
      expect(dmg(frozen), (18 * 1.3).round());
      // Marked stacks both Ki Mark (+25%) and Postura Inabalável (+30%).
      expect(dmg(marked), (18 * 1.25 * 1.3).round());

      // Incoming damage reduction & shield absorption record return.
      final takenNoShield = engine.computePlayerDamageTaken(
        rawDamage: 20,
        currentShield: 0,
        boons: boons,
      );
      expect(takenNoShield.shieldAbsorbed, 0);
      expect(takenNoShield.hpDamage, 17);

      final takenWithShield = engine.computePlayerDamageTaken(
        rawDamage: 20,
        currentShield: 15,
        boons: boons,
      );
      expect(takenWithShield.shieldAbsorbed, 15);
      expect(takenWithShield.hpDamage, 2);

      final takenUnmitigated = engine.computePlayerDamageTaken(
        rawDamage: 20,
        currentShield: 12,
        boons: const [],
      );
      expect(takenUnmitigated.shieldAbsorbed, 12);
      expect(takenUnmitigated.hpDamage, 8);
    });
  });

  group('Taegeuk Fury dominant Trigram', () {
    EquippedBoon b(BoonId id) =>
        EquippedBoon(id: id, rarity: BoonRarity.common);

    HitResult furyHit(
      List<EquippedBoon> boons, {
      bool boss = false,
      CombatTarget? other,
    }) {
      final target = CombatTarget(
        id: 't',
        position: Vector2(20, 0),
        hp: 5000,
        isBoss: boss,
      );
      _lastFuryTarget = target;
      return engine.resolveMeleeHit(
        swing: _swing(action: FighterAction.fury, arcRadians: 2 * pi),
        target: target,
        allTargets: [target, ?other],
        meta: MetaProgress(),
        boons: boons,
        rng: _FixedRandom(0.99),
      );
    }

    test('no boons is pure kinetic', () {
      final r = furyHit(const []);
      expect(r.triggeredEffects.where((e) => e.startsWith('fury_')), isEmpty);
      expect(_lastFuryTarget.status.isBurning, isFalse);
      expect(_lastFuryTarget.status.isStunned, isFalse);
    });

    test('Geon chains lightning to nearest other target', () {
      final other = CombatTarget(id: 'o', position: Vector2(60, 0), hp: 500);
      final r = furyHit([b(BoonId.chuteRelampago)], other: other);
      expect(r.triggeredEffects, contains('fury_geon'));
      expect(r.chainHits.single.targetId, 'o');
      expect(other.hp, lessThan(500));
    });

    test('Ri burns', () {
      final r = furyHit([b(BoonId.tornadoSolar)]);
      expect(r.triggeredEffects, contains('fury_ri'));
      expect(_lastFuryTarget.status.isBurning, isTrue);
    });

    test('Gam chills and freezes non-boss only', () {
      var r = furyHit([b(BoonId.mareGelida)]);
      expect(r.triggeredEffects, contains('fury_gam'));
      expect(_lastFuryTarget.status.isChilled, isTrue);
      expect(_lastFuryTarget.status.isFrozen, isTrue);
      r = furyHit([b(BoonId.mareGelida)], boss: true);
      expect(_lastFuryTarget.status.isChilled, isTrue);
      expect(_lastFuryTarget.status.isFrozen, isFalse);
    });

    test('Gon stuns 1.0s, 0.5s on boss', () {
      var r = furyHit([b(BoonId.forcaDaRocha)]);
      expect(r.triggeredEffects, contains('fury_gon'));
      expect(_lastFuryTarget.status.stunTimer, closeTo(1.0, 1e-9));
      furyHit([b(BoonId.forcaDaRocha)], boss: true);
      expect(_lastFuryTarget.status.stunTimer, closeTo(0.5, 1e-9));
    });

    test('dominant trigram by count and tie uses first owned', () {
      expect(
        CombatEngine.dominantTrigram([
          b(BoonId.tornadoSolar),
          b(BoonId.mareGelida),
          b(BoonId.fluxoSereno),
        ]),
        Trigram.gam,
      );
      expect(
        CombatEngine.dominantTrigram([
          b(BoonId.mareGelida),
          b(BoonId.tornadoSolar),
        ]),
        Trigram.gam,
      );
      expect(CombatEngine.dominantTrigram(const []), isNull);
    });

    test('non-fury swings do not trigger fury effects', () {
      final target = CombatTarget(id: 't', position: Vector2(20, 0), hp: 500);
      final r = engine.resolveMeleeHit(
        swing: _swing(),
        target: target,
        allTargets: [target],
        meta: MetaProgress(),
        boons: [b(BoonId.forcaDaRocha)],
        rng: _FixedRandom(0.99),
      );
      expect(r.triggeredEffects.where((e) => e.startsWith('fury_')), isEmpty);
    });
  });

  group('v2.0 - class passives, dynamic shield cap, DR cap, ginsengBonusHp', () {
    test('minRangeExclusive prevents double-hit in close range and hits outer wind cone', () {
      final windSwing = AttackSwingEvent(
        action: FighterAction.kick3,
        origin: Vector2.zero(),
        direction: Vector2(1, 0),
        range: 48.0 + 14.0,
        minRangeExclusive: 48.0,
        arcRadians: 60.0 * pi / 180.0,
        damageScale: 1.6 * 0.40,
        knockback: 116.0,
        breaksGuard: false,
        isDashKick: false,
        isCounterEmpowered: false,
      );

      final insidePrimary = CombatTarget(
        id: 'close',
        position: Vector2(40, 0),
        radius: 12.0,
        hp: 100,
      ); // dist 40 <= 48 + 12
      final exactBoundary = CombatTarget(
        id: 'boundary',
        position: Vector2(60, 0),
        radius: 12.0,
        hp: 100,
      ); // dist 60 <= 48 + 12
      final inWindBand = CombatTarget(
        id: 'wind',
        position: Vector2(68, 0),
        radius: 12.0,
        hp: 100,
      ); // 60 < 68 <= 74
      final outsideWind = CombatTarget(
        id: 'far',
        position: Vector2(78, 0),
        radius: 12.0,
        hp: 100,
      ); // 78 > 74

      expect(
        CombatEngine.isTargetInSwingArc(
          swing: windSwing,
          target: insidePrimary,
          boons: const [],
        ),
        isFalse,
      );
      expect(
        CombatEngine.isTargetInSwingArc(
          swing: windSwing,
          target: exactBoundary,
          boons: const [],
        ),
        isFalse,
      );
      expect(
        CombatEngine.isTargetInSwingArc(
          swing: windSwing,
          target: inWindBand,
          boons: const [],
        ),
        isTrue,
      );
      expect(
        CombatEngine.isTargetInSwingArc(
          swing: windSwing,
          target: outsideWind,
          boons: const [],
        ),
        isFalse,
      );
    });

    test('lutadorTrovao dashKick arcs lightning on-hit to 1 nearest living target within 95px', () {
      final meta = _metaWithClass(HeroClassId.lutadorTrovao);
      const stats = HeroBuildStats(
        activeClassId: HeroClassId.lutadorTrovao,
        damageMultiplier: 1.2,
        hasThunderDashArc: true,
      );
      final primary = CombatTarget(id: 'p', position: Vector2(20, 0), hp: 100);
      final near = CombatTarget(id: 'n', position: Vector2(90, 0), hp: 100);
      final secondNear = CombatTarget(
        id: 'n2',
        position: Vector2(105, 0),
        hp: 100,
      );
      final far = CombatTarget(id: 'f', position: Vector2(130, 0), hp: 100);

      final dashHit = engine.resolveMeleeHit(
        swing: _swing(action: FighterAction.dashKick, isDashKick: true),
        target: primary,
        allTargets: [primary, near, secondNear, far],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
        buildStats: stats,
      );

      final expectedArc = (CombatEngine.baseKickDamage * 0.50 * 1.2).round();
      expect(dashHit.triggeredEffects, contains('lutadorTrovaoArc'));
      expect(dashHit.chainHits, hasLength(1));
      expect(dashHit.chainHits.single.targetId, 'n');
      expect(dashHit.chainHits.single.damage, expectedArc);
      expect(near.hp, 100 - expectedArc);
      expect(secondNear.hp, 100);
      expect(far.hp, 100);

      // Non-dashKick does not trigger thunder arc.
      final normalHit = engine.resolveMeleeHit(
        swing: _swing(action: FighterAction.kick1, isDashKick: false),
        target: primary,
        allTargets: [primary, near],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
        buildStats: stats,
      );
      expect(normalHit.chainHits, isEmpty);
      expect(normalHit.triggeredEffects, isNot(contains('lutadorTrovaoArc')));

      // No target in 95px -> no arc.
      final soloHit = engine.resolveMeleeHit(
        swing: _swing(action: FighterAction.dashKick, isDashKick: true),
        target: primary,
        allTargets: [primary, far],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
        buildStats: stats,
      );
      expect(soloHit.chainHits, isEmpty);
      expect(soloHit.triggeredEffects, isNot(contains('lutadorTrovaoArc')));
    });

    test('invocadorKi boosts Ki damage +30% and triggerBoonAoE: false skips Ki boon AoE/bounces', () {
      final meta = _metaWithClass(HeroClassId.invocadorKi);
      final target = CombatTarget(id: 't1', position: Vector2(50, 0), hp: 200);
      final neighbor = CombatTarget(id: 't2', position: Vector2(80, 0), hp: 200);
      const boons = [
        EquippedBoon(id: BoonId.kihapTempestuoso, rarity: BoonRarity.common),
        EquippedBoon(id: BoonId.ondaDeLotus, rarity: BoonRarity.common),
      ];

      final firstHit = engine.resolveKiHit(
        target: target,
        allTargets: [target, neighbor],
        meta: meta,
        boons: boons,
        rng: _FixedRandom(0.99),
        triggerBoonAoE: true,
      );
      expect(firstHit.damage, (CombatEngine.baseKiDamage * 1.30).round());
      expect(firstHit.triggeredEffects, contains('kihapTempestuoso'));
      expect(firstHit.triggeredEffects, contains('ondaDeLotus'));
      expect(firstHit.chainHits, isNotEmpty);

      final target2 = CombatTarget(id: 't3', position: Vector2(50, 0), hp: 200);
      final neighbor2 = CombatTarget(
        id: 't4',
        position: Vector2(80, 0),
        hp: 200,
      );
      final piercedHit = engine.resolveKiHit(
        target: target2,
        allTargets: [target2, neighbor2],
        meta: meta,
        boons: boons,
        rng: _FixedRandom(0.99),
        triggerBoonAoE: false,
      );
      expect(piercedHit.damage, (CombatEngine.baseKiDamage * 1.30).round());
      expect(piercedHit.triggeredEffects, contains('kiMarkApplied'));
      expect(piercedHit.triggeredEffects, isNot(contains('kihapTempestuoso')));
      expect(piercedHit.triggeredEffects, isNot(contains('ondaDeLotus')));
      expect(piercedHit.chainHits, isEmpty);
      expect(neighbor2.hp, 200);
    });

    test('mongeBastao deals +25% Special damage only while frontal shield is active', () {
      final meta = _metaWithClass(HeroClassId.mongeBastao);
      final shielded = CombatTarget(
        id: 'm1',
        position: Vector2(30, 0),
        facing: Vector2(-1, 0),
        hasFrontalShield: true,
        shieldBrokenTimer: 0.0,
        hp: 200,
      );
      final broken = CombatTarget(
        id: 'm2',
        position: Vector2(30, 0),
        facing: Vector2(-1, 0),
        hasFrontalShield: true,
        shieldBrokenTimer: 1.5,
        hp: 200,
      );

      final activeGuardHit = engine.resolveMeleeHit(
        swing: _swing(
          action: FighterAction.special,
          damageScale: 1.8,
          breaksGuard: true,
        ),
        target: shielded,
        allTargets: [shielded],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
      );
      expect(activeGuardHit.guardBroken, isTrue);
      expect(activeGuardHit.triggeredEffects, contains('mongeBastaoGuardBonus'));
      expect(activeGuardHit.damage, (18.0 * 1.8 * 1.25).round());

      final brokenGuardHit = engine.resolveMeleeHit(
        swing: _swing(
          action: FighterAction.special,
          damageScale: 1.8,
          breaksGuard: true,
        ),
        target: broken,
        allTargets: [broken],
        meta: meta,
        boons: const [],
        rng: _FixedRandom(0.99),
      );
      expect(brokenGuardHit.guardBroken, isFalse);
      expect(
        brokenGuardHit.triggeredEffects,
        isNot(contains('mongeBastaoGuardBonus')),
      );
      expect(brokenGuardHit.damage, (18.0 * 1.8).round());
    });

    test('Muralha de Jade uses dynamic ceiling with guardiaoFerro and global 80 cap', () {
      final ironMeta = _metaWithClass(HeroClassId.guardiaoFerro);
      const jadeBoons = [
        EquippedBoon(id: BoonId.muralhaDeJade, rarity: BoonRarity.common),
      ];

      final d1 = engine.onDashStart(
        origin: Vector2.zero(),
        allTargets: const [],
        boons: jadeBoons,
        currentShield: 20,
        meta: ironMeta,
      );
      expect(d1.shieldGranted, 15);
      expect(d1.newShield, 35);
      expect(engine.roomJadeShieldGranted, 15);

      final d2 = engine.onDashStart(
        origin: Vector2.zero(),
        allTargets: const [],
        boons: jadeBoons,
        currentShield: d1.newShield,
        meta: ironMeta,
      );
      expect(d2.shieldGranted, 5);
      expect(d2.newShield, 40);
      expect(engine.roomJadeShieldGranted, 20);

      // Global max cap of 80 even with startingShield == 60.
      engine.resetRoomState();
      final dHigh = engine.onDashStart(
        origin: Vector2.zero(),
        allTargets: const [],
        boons: jadeBoons,
        currentShield: 72,
        buildStats: const HeroBuildStats(startingShield: 60),
      );
      expect(dHigh.shieldGranted, 8);
      expect(dHigh.newShield, GameConstants.maxTotalShieldCap);
    });

    test('guardiaoFerro HP/DR and computePlayerDamageTaken hard-cap DR at 0.60', () {
      final ironMeta = _metaWithClass(HeroClassId.guardiaoFerro);
      expect(
        CombatEngine.computeMaxHp(meta: ironMeta, boons: const []),
        135,
      );

      final withFonteAndGinseng = CombatEngine.computeMaxHp(
        meta: ironMeta,
        boons: const [
          EquippedBoon(id: BoonId.fonteDaMontanha, rarity: BoonRarity.common),
        ],
        ginsengBonusHp: 25,
      );
      expect(withFonteAndGinseng, (135 * 1.15).round() + 25);

      // guardiaoFerro (0.15) + Postura Inabalável (0.15) = 0.30 DR.
      final ironTaken = engine.computePlayerDamageTaken(
        rawDamage: 100,
        currentShield: 0,
        boons: const [
          EquippedBoon(id: BoonId.posturaInabalavel, rarity: BoonRarity.common),
        ],
        meta: ironMeta,
      );
      expect(ironTaken.hpDamage, 70);

      // Hard cap 0.60 even if buildStats DR (0.55) + Postura (0.15) = 0.70.
      final cappedTaken = engine.computePlayerDamageTaken(
        rawDamage: 100,
        currentShield: 0,
        boons: const [
          EquippedBoon(id: BoonId.posturaInabalavel, rarity: BoonRarity.common),
        ],
        buildStats: const HeroBuildStats(damageReduction: 0.55),
      );
      expect(cappedTaken.hpDamage, 40);
    });
  });
}
