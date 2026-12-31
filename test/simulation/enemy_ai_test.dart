import 'dart:math';

import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/models/boon.dart';
import 'package:taegeuk_strike/models/run_state.dart';
import 'package:taegeuk_strike/simulation/arena_geometry.dart';
import 'package:taegeuk_strike/simulation/enemy_ai.dart';

/// Advances [enemy] through [controller] in realistic fixed simulation ticks
/// (`dt = 0.02s`, safely below `GameConstants.maxDt`), returning the aggregated
/// outputs across all ticks.
List<EnemyStepOutput> _stepFor(
  EnemyAIController controller,
  EnemyInstance enemy,
  double totalSeconds,
  Vector2 playerPos,
  ArenaBounds arena, {
  double dt = 0.02,
}) {
  final outputs = <EnemyStepOutput>[];
  var elapsed = 0.0;
  while (elapsed + 1e-9 < totalSeconds) {
    final step = min(dt, totalSeconds - elapsed);
    outputs.add(controller.updateEnemy(enemy, step, playerPos, arena));
    elapsed += step;
  }
  return outputs;
}

bool _isInsidePlayable(EnemyInstance enemy, ArenaBounds arena) {
  final r = arena.playableRect;
  return enemy.position.x >= r.left + enemy.radius - 1e-6 &&
      enemy.position.x <= r.right - enemy.radius + 1e-6 &&
      enemy.position.y >= r.top + enemy.radius - 1e-6 &&
      enemy.position.y <= r.bottom - enemy.radius + 1e-6;
}

void main() {
  late EnemyAIController controller;
  late ArenaBounds arena;

  setUp(() {
    controller = EnemyAIController();
    arena = ArenaLayouts.forBiome(Biome.hanokCourtyard);
  });

  group('recrutaSombrio', () {
    test('chases player then telegraphs for exactly 0.40s with red flash before lunging', () {
      final enemy = EnemyInstance.create(
        id: 'r1',
        type: EnemyType.recrutaSombrio,
        position: Vector2(260, 220),
        initialCooldown: 0.0,
      );
      final playerPos = Vector2(300, 220);

      // Enters telegraph immediately once inside melee range with cooldown 0.
      controller.updateEnemy(enemy, 0.02, playerPos, arena);
      expect(enemy.aiState, EnemyAIState.telegraph);
      expect(enemy.activeTelegraph, isNotNull);
      expect(enemy.activeTelegraph!.shape, TelegraphShape.flash);
      expect(enemy.activeTelegraph!.progress, closeTo(0.0, 1e-4));

      // Still telegraphing just before the full 0.40s completes.
      _stepFor(controller, enemy, 0.36, playerPos, arena);
      expect(enemy.aiState, EnemyAIState.telegraph);
      expect(enemy.activeTelegraph!.progress, closeTo(0.36 / 0.40, 1e-3));

      // Crosses 0.40s into attack and emits a lunge melee hitbox.
      final attackOutputs = _stepFor(controller, enemy, 0.04, playerPos, arena);
      expect(enemy.aiState, EnemyAIState.attack);
      expect(attackOutputs.any((o) => o.meleeHitbox != null), isTrue);
      expect(enemy.position.x, greaterThan(260));
      expect(_isInsidePlayable(enemy, arena), isTrue);
    });
  });

  group('arqueiroEspiritual', () {
    test('kites away when too close and telegraphs 0.65s laserLine before firing arrow', () {
      final enemy = EnemyInstance.create(
        id: 'a1',
        type: EnemyType.arqueiroEspiritual,
        position: Vector2(300, 220),
        initialCooldown: 1.0,
      );
      final closePlayer = Vector2(260, 220);

      // Moves away while on cooldown because player is inside kite distance.
      final startX = enemy.position.x;
      _stepFor(controller, enemy, 0.20, closePlayer, arena);
      expect(enemy.position.x, greaterThan(startX));

      // Once cooldown expires, enters 0.65s laserLine telegraph.
      enemy.attackCooldown = 0.0;
      controller.updateEnemy(enemy, 0.02, closePlayer, arena);
      expect(enemy.aiState, EnemyAIState.telegraph);
      expect(enemy.activeTelegraph, isNotNull);
      expect(enemy.activeTelegraph!.shape, TelegraphShape.laserLine);

      // Still telegraphing at 0.62s.
      _stepFor(controller, enemy, 0.60, closePlayer, arena);
      expect(enemy.aiState, EnemyAIState.telegraph);

      // Fires spirit arrow projectile after 0.65s.
      final outputs = _stepFor(controller, enemy, 0.06, closePlayer, arena);
      final fired = outputs.expand((o) => o.projectiles).toList();
      expect(fired, hasLength(1));
      expect(fired.first.velocity.length, greaterThan(200));
      expect(fired.first.damage, greaterThan(0));
    });
  });

  group('mongeEscudo', () {
    test('hasFrontalShield true and turns slowly toward flanking player', () {
      final enemy = EnemyInstance.create(
        id: 'm1',
        type: EnemyType.mongeEscudo,
        position: Vector2(360, 220),
        initialCooldown: 2.0,
      );
      enemy.facing = Vector2(1, 0);
      expect(enemy.hasFrontalShield, isTrue);

      final behindPlayer = Vector2(260, 220);
      _stepFor(controller, enemy, 0.10, behindPlayer, arena);

      // Turns gradually rather than snapping instantly 180 degrees.
      expect(enemy.facing.x, greaterThan(0.5));
    });

    test('does not snap shield 180 degrees onto flanking player when attackCooldown is 0', () {
      final enemy = EnemyInstance.create(
        id: 'm_flank',
        type: EnemyType.mongeEscudo,
        position: Vector2(360, 220),
        initialCooldown: 0.0,
      );
      enemy.facing = Vector2(1, 0);

      // Player stands close (40px <= 56px) directly behind the monk's shield.
      final behindPlayer = Vector2(320, 220);
      controller.updateEnemy(enemy, 0.02, behindPlayer, arena);

      expect(enemy.aiState, EnemyAIState.chase);
      expect(enemy.activeTelegraph, isNull);
      expect(enemy.facing.x, greaterThan(0.95));

      // Still rotates slowly over subsequent ticks until player is in front.
      _stepFor(controller, enemy, 0.20, behindPlayer, arena);
      expect(enemy.facing.x, greaterThan(0.5));
    });

    test('starts shieldBash only when player lies in frontal arc without snapping facing', () {
      final enemy = EnemyInstance.create(
        id: 'm_front',
        type: EnemyType.mongeEscudo,
        position: Vector2(360, 220),
        initialCooldown: 0.0,
      );
      final initialFacing = Vector2(1, 0);
      enemy.facing = initialFacing.clone();

      // Player is 40px ahead and 40 degrees off-axis (inside pi*0.85 frontal cone).
      final angle = 40.0 * pi / 180.0;
      final frontPlayer =
          enemy.position + Vector2(cos(angle), sin(angle)) * 40.0;
      controller.updateEnemy(enemy, 0.02, frontPlayer, arena);

      expect(enemy.aiState, EnemyAIState.telegraph);
      expect(enemy.activePattern, EnemyAttackPattern.shieldBash);
      expect(enemy.facing.x, closeTo(initialFacing.x, 1e-6));
      expect(enemy.facing.y, closeTo(initialFacing.y, 1e-6));
      expect(enemy.attackDirection.x, closeTo(initialFacing.x, 1e-6));
      expect(enemy.attackDirection.y, closeTo(initialFacing.y, 1e-6));
    });
  });

  group('assassinoBambu', () {
    test('shimmers during telegraph before executing rapid blink-dash', () {
      final enemy = EnemyInstance.create(
        id: 'b1',
        type: EnemyType.assassinoBambu,
        position: Vector2(260, 220),
        initialCooldown: 0.0,
      );
      final playerPos = Vector2(340, 220);

      controller.updateEnemy(enemy, 0.02, playerPos, arena);
      expect(enemy.aiState, EnemyAIState.telegraph);
      expect(enemy.isShimmering, isTrue);
      expect(enemy.activeTelegraph, isNotNull);

      final preDashPos = enemy.position.clone();
      final outputs = _stepFor(controller, enemy, 0.44, playerPos, arena);
      expect(enemy.aiState, EnemyAIState.attack);
      expect(enemy.isShimmering, isFalse);
      expect(enemy.position.distanceTo(preDashPos), greaterThan(20.0));
      expect(outputs.any((o) => o.meleeHitbox != null), isTrue);
    });
  });

  group('guardaRealLanca (Mini-Boss)', () {
    test('isBoss true, alternates spear thrust and 180 coneSweep, summons reinforcements once at <= 50% HP', () {
      final bossArena = ArenaLayouts.forBiome(
        Biome.hanokCourtyard,
        isBossRoom: true,
      );
      final boss = EnemyInstance.create(
        id: 'mini_boss',
        type: EnemyType.guardaRealLanca,
        position: bossArena.center,
        initialCooldown: 0.0,
      );
      expect(boss.isBoss, isTrue);
      expect(boss.summonedReinforcements, isFalse);

      final playerPos = bossArena.center + Vector2(90, 0);

      // First pattern: spear thrust (laserLine).
      controller.updateEnemy(boss, 0.02, playerPos, bossArena);
      expect(boss.aiState, EnemyAIState.telegraph);
      expect(boss.activeTelegraph!.shape, TelegraphShape.laserLine);

      // Complete thrust + recovery.
      _stepFor(controller, boss, 1.80, playerPos, bossArena);

      // Second pattern: 180-degree coneSweep.
      if (boss.aiState != EnemyAIState.telegraph) {
        _stepFor(controller, boss, 0.50, playerPos, bossArena);
      }
      expect(boss.activeTelegraph?.shape, TelegraphShape.coneSweep);
      expect(boss.activeTelegraph!.arcRadians, closeTo(pi, 1e-4));

      // Drop HP to exactly 50% -> summons reinforcements once.
      boss.hp = boss.maxHp ~/ 2;
      final summonOut = controller.updateEnemy(
        boss,
        0.02,
        playerPos,
        bossArena,
      );
      expect(boss.summonedReinforcements, isTrue);
      expect(summonOut.summonedEnemies, isNotEmpty);
      for (final s in summonOut.summonedEnemies) {
        expect(_isInsidePlayable(s, bossArena), isTrue);
      }

      // Subsequent ticks never summon again.
      boss.hp = boss.maxHp ~/ 4;
      final nextOut = controller.updateEnemy(boss, 0.02, playerPos, bossArena);
      expect(nextOut.summonedEnemies, isEmpty);
    });

    test('does not summon reinforcements if killed in one blow', () {
      final bossArena = ArenaLayouts.forBiome(
        Biome.hanokCourtyard,
        isBossRoom: true,
      );
      final boss = EnemyInstance.create(
        id: 'mini_boss_dead',
        type: EnemyType.guardaRealLanca,
        position: bossArena.center,
      );
      boss.hp = 0;

      final out = controller.updateEnemy(
        boss,
        0.02,
        bossArena.center,
        bossArena,
      );
      expect(boss.aiState, EnemyAIState.dead);
      expect(out.summonedEnemies, isEmpty);
      expect(boss.summonedReinforcements, isFalse);
    });
  });

  group('graoMestreBaekho (Final Boss)', () {
    test('transitions to bossPhase 2 at <= 50% HP, spawns 2 baekhoClones once, and fires 4-way Trigram crossWave', () {
      final bossArena = ArenaLayouts.forBiome(
        Biome.mountainTemple,
        isBossRoom: true,
      );
      final boss = EnemyInstance.create(
        id: 'baekho',
        type: EnemyType.graoMestreBaekho,
        position: bossArena.center,
        initialCooldown: 0.0,
      );
      expect(boss.isBoss, isTrue);
      expect(boss.bossPhase, 1);

      final playerPos = bossArena.center + Vector2(100, 0);

      // Phase 1 emits at least one valid pattern telegraph.
      controller.updateEnemy(boss, 0.02, playerPos, bossArena);
      expect(boss.aiState, EnemyAIState.telegraph);
      expect(boss.bossPhase, 1);

      // Drop HP to 50% -> Phase 2 transition + 2 baekhoClones spawned once.
      boss.hp = boss.maxHp ~/ 2;
      final p2Out = controller.updateEnemy(boss, 0.02, playerPos, bossArena);
      expect(boss.bossPhase, 2);
      expect(p2Out.triggeredPhase2, isTrue);
      expect(boss.summonedReinforcements, isTrue);
      expect(p2Out.summonedEnemies, hasLength(2));
      expect(
        p2Out.summonedEnemies.every((e) => e.type == EnemyType.baekhoClone),
        isTrue,
      );
      for (final clone in p2Out.summonedEnemies) {
        expect(_isInsidePlayable(clone, bossArena), isTrue);
      }

      // Does not spawn more clones or re-trigger Phase 2.
      final followOut = controller.updateEnemy(
        boss,
        0.02,
        playerPos,
        bossArena,
      );
      expect(followOut.triggeredPhase2, isFalse);
      expect(followOut.summonedEnemies, isEmpty);

      // First Phase 2 attack telegraphs crossWave and fires 4 Trigram projectiles.
      expect(boss.aiState, EnemyAIState.telegraph);
      expect(boss.activeTelegraph?.shape, TelegraphShape.crossWave);

      final outputs = _stepFor(controller, boss, 0.80, playerPos, bossArena);
      final crossProjectiles = outputs.expand((o) => o.projectiles).toList();
      expect(crossProjectiles, hasLength(4));
      final colors = crossProjectiles.map((p) => p.color).toSet();
      expect(colors, {
        Trigram.geon.color,
        Trigram.ri.color,
        Trigram.gam.color,
        Trigram.gon.color,
      });
    });

    test('Phase 1 executes martial dash, crescent kick projectile, and circleAoe shockwave', () {
      final bossArena = ArenaLayouts.forBiome(
        Biome.mountainTemple,
        isBossRoom: true,
      );
      final boss = EnemyInstance.create(
        id: 'baekho_p1',
        type: EnemyType.graoMestreBaekho,
        position: bossArena.center,
        initialCooldown: 0.0,
      );
      final playerPos = bossArena.center + Vector2(95, 0);

      final seenShapes = <TelegraphShape>{};
      final seenProjectiles = <EnemyProjectileSpec>[];
      for (var i = 0; i < 260; i++) {
        final out = controller.updateEnemy(boss, 0.02, playerPos, bossArena);
        if (boss.activeTelegraph != null) {
          seenShapes.add(boss.activeTelegraph!.shape);
        }
        seenProjectiles.addAll(out.projectiles);
      }

      expect(seenShapes, contains(TelegraphShape.laserLine));
      expect(seenShapes, contains(TelegraphShape.flash));
      expect(seenShapes, contains(TelegraphShape.circleAoe));
      expect(seenProjectiles, isNotEmpty);
    });
  });

  group('bonecoTreino (Dojang Dummy)', () {
    test('never dies and periodically telegraphs a slow swing for Perfect Dodge practice', () {
      final dojang = ArenaLayouts.forBiome(Biome.dojang);
      final dummy = EnemyInstance.create(
        id: 'dummy',
        type: EnemyType.bonecoTreino,
        position: dojang.center + Vector2(60, 0),
      );
      expect(dummy.isDummy, isTrue);

      // Even if forced to 0 HP, dummy stays alive and never enters dead state.
      dummy.hp = 0;
      final startPos = dummy.position.clone();
      final outputs = _stepFor(controller, dummy, 4.0, dojang.center, dojang);

      expect(dummy.hp, greaterThanOrEqualTo(1));
      expect(dummy.aiState, isNot(EnemyAIState.dead));
      expect(dummy.position.distanceTo(startPos), closeTo(0.0, 1e-4));
      expect(outputs.any((o) => o.meleeHitbox != null), isTrue);
    });
  });

  group('Status effects & bounds safety', () {
    test('frozen/stunned enemies pause telegraph and attack progress', () {
      final enemy = EnemyInstance.create(
        id: 'r_frozen',
        type: EnemyType.recrutaSombrio,
        position: Vector2(260, 220),
        initialCooldown: 0.0,
      );
      final playerPos = Vector2(290, 220);

      // Step 1 enters telegraph at progress 0.0; step 2 advances by 0.05s (0.125).
      controller.updateEnemy(enemy, 0.02, playerPos, arena);
      controller.updateEnemy(enemy, 0.05, playerPos, arena);
      final frozenProgress = enemy.activeTelegraph!.progress;
      expect(frozenProgress, closeTo(0.05 / 0.40, 1e-6));
      final frozenPos = enemy.position.clone();
      enemy.hitFlashTimer = 0.10;
      enemy.status.applyFreeze(1.0);

      final out = controller.updateEnemy(enemy, 0.05, playerPos, arena);
      expect(enemy.activeTelegraph!.progress, closeTo(frozenProgress, 1e-6));
      expect(enemy.position.distanceTo(frozenPos), closeTo(0.0, 1e-6));
      expect(out.meleeHitbox, isNull);
      expect(enemy.hitFlashTimer, closeTo(0.05, 1e-6));

      // Stun also pauses completely.
      enemy.status.freezeTimer = 0.0;
      enemy.status.applyStun(1.0);
      controller.updateEnemy(enemy, 0.05, playerPos, arena);
      expect(enemy.activeTelegraph!.progress, closeTo(frozenProgress, 1e-6));
    });

    test('chilled enemies advance telegraph at 0.7x speed', () {
      final normal = EnemyInstance.create(
        id: 'r_norm',
        type: EnemyType.recrutaSombrio,
        position: Vector2(260, 220),
        initialCooldown: 0.0,
      );
      final chilled = EnemyInstance.create(
        id: 'r_chill',
        type: EnemyType.recrutaSombrio,
        position: Vector2(260, 220),
        initialCooldown: 0.0,
      );
      chilled.status.applyChill(2.0);
      final playerPos = Vector2(290, 220);

      // Step 1 enters telegraph on both; step 2 compares non-zero progress.
      controller.updateEnemy(normal, 0.02, playerPos, arena);
      controller.updateEnemy(chilled, 0.02, playerPos, arena);
      controller.updateEnemy(normal, 0.05, playerPos, arena);
      controller.updateEnemy(chilled, 0.05, playerPos, arena);

      expect(normal.activeTelegraph!.progress, closeTo(0.05 / 0.40, 1e-5));
      expect(
        chilled.activeTelegraph!.progress,
        closeTo(normal.activeTelegraph!.progress * 0.7, 1e-5),
      );
    });

    test('soft separation pushes stacked enemies apart while staying inside arena bounds', () {
      final e1 = EnemyInstance.create(
        id: 's1',
        type: EnemyType.recrutaSombrio,
        position: Vector2(
          arena.playableRect.left + 12,
          arena.playableRect.top + 12,
        ),
      );
      final e2 = EnemyInstance.create(
        id: 's2',
        type: EnemyType.recrutaSombrio,
        position: Vector2(
          arena.playableRect.left + 12,
          arena.playableRect.top + 12,
        ),
      );
      final enemies = [e1, e2];

      EnemyAIController.applySeparation(enemies, arena, 0.05);

      expect(e1.position.distanceTo(e2.position), greaterThan(0.5));
      expect(_isInsidePlayable(e1, arena), isTrue);
      expect(_isInsidePlayable(e2, arena), isTrue);
    });

    test('separation ignores enemies in telegraph or attack state', () {
      for (final state in [EnemyAIState.telegraph, EnemyAIState.attack]) {
        final pos = Vector2(arena.center.x, arena.center.y);
        final e1 = EnemyInstance.create(
          id: 'c1',
          type: EnemyType.recrutaSombrio,
          position: pos,
        )..aiState = state;
        final e2 = EnemyInstance.create(
          id: 'c2',
          type: EnemyType.recrutaSombrio,
          position: pos + Vector2(2, 0),
        );
        final p1 = e1.position.clone();
        final p2 = e2.position.clone();
        EnemyAIController.applySeparation([e1, e2], arena, 0.05);
        expect(e1.position, p1);
        expect(e2.position, p2);
      }
    });

    test('high-speed blink-dash stays strictly inside playableRect', () {
      final edgeAssassin = EnemyInstance.create(
        id: 'b_edge',
        type: EnemyType.assassinoBambu,
        position: Vector2(arena.playableRect.right - 20, arena.center.y),
        initialCooldown: 0.0,
      );
      final outsidePlayer = Vector2(
        arena.playableRect.right + 80,
        arena.center.y,
      );

      _stepFor(controller, edgeAssassin, 0.65, outsidePlayer, arena);
      expect(_isInsidePlayable(edgeAssassin, arena), isTrue);
    });

    test(
      'EnemyThreatHitbox.containsCircle respects range and angular cone',
      () {
        final cone = EnemyThreatHitbox(
          sourceEnemyId: 'boss',
          shape: TelegraphShape.coneSweep,
          origin: Vector2(100, 100),
          direction: Vector2(1, 0),
          range: 60,
          arcRadians: pi,
          damage: 20,
        );
        expect(cone.containsCircle(Vector2(140, 100), 10), isTrue);
        expect(cone.containsCircle(Vector2(100, 150), 10), isTrue);
        expect(cone.containsCircle(Vector2(55, 100), 10), isFalse);
        expect(cone.containsCircle(Vector2(190, 100), 10), isFalse);
      },
    );
  });
}
