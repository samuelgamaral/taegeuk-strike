import 'dart:math';

import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/core/constants.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/models/boon.dart';
import 'package:taegeuk_strike/models/constellation_catalog.dart';
import 'package:taegeuk_strike/models/constellation_tree.dart';
import 'package:taegeuk_strike/models/hero_build.dart';
import 'package:taegeuk_strike/simulation/arena_geometry.dart';
import 'package:taegeuk_strike/simulation/movement_controller.dart';

ArenaBounds _openArena() {
  return ArenaBounds(
    outerWidth: 720,
    outerHeight: 460,
    playableRect: const Rect.fromLTWH(40, 40, 640, 380),
  );
}

MetaProgress _metaWithBeltNodes(int nodeCount) {
  return MetaProgress(
    unlockedNodeIds: {for (var i = 0; i <= nodeCount; i++) i},
  );
}

MetaProgress _metaWithClass(HeroClassId classId) {
  final nodeId = ConstellationTree.instance.classNodeId(classId);
  return MetaProgress(
    unlockedNodeIds: {0, ?nodeId},
    loadout: HeroLoadout(activeClassId: classId),
  );
}

void main() {
  group('MovementController - analog movement & clamping', () {
    test('enforces 0.12 deadzone, proportional speed, accel, decel, and belt/boon bonuses', () {
      final arena = _openArena();
      final base = MovementController(initialPosition: Vector2(360, 230));

      // Inside deadzone -> zero velocity & zero movement.
      base.update(0.02, MovementInput(stick: Vector2(0.10, 0.05)), arena);
      expect(base.velocity.length, closeTo(0.0, 1e-6));
      expect(base.position.x, closeTo(360.0, 1e-6));
      expect(base.position.y, closeTo(230.0, 1e-6));

      // Half effective stick above deadzone (0.12 + 0.5 * 0.88 = 0.56).
      for (var i = 0; i < 6; i++) {
        base.update(0.01, MovementInput(stick: Vector2(0.56, 0.0)), arena);
      }
      expect(
        base.velocity.x,
        closeTo(GameConstants.playerMoveSpeed * 0.5, 0.5),
      );

      // Full stick ramps up to full move speed within ~45ms.
      base.update(0.05, MovementInput(stick: Vector2(1.0, 0.0)), arena);
      expect(base.velocity.x, closeTo(GameConstants.playerMoveSpeed, 1e-3));

      // Releasing stick decelerates firmly to 0 within ~55ms (no icy slide).
      base.update(0.03, MovementInput.idle(), arena);
      expect(base.velocity.x, greaterThan(0));
      expect(base.velocity.x, lessThan(GameConstants.playerMoveSpeed));
      base.update(0.03, MovementInput.idle(), arena);
      expect(base.velocity.length, closeTo(0.0, 1e-6));

      // Yellow Belt (5 nodes -> +5%) + Vento Celeste (+15%) speed modifiers.
      final yellowMeta = _metaWithBeltNodes(5);
      final boosted = MovementController(
        initialPosition: Vector2(360, 230),
        meta: yellowMeta,
        boons: const [
          EquippedBoon(id: BoonId.ventoCeleste, rarity: BoonRarity.common),
        ],
      );
      final expectedSpeed =
          GameConstants.playerMoveSpeed *
          ConstellationStatsResolver.resolve(yellowMeta).moveSpeedMultiplier *
          1.15;
      for (var i = 0; i < 4; i++) {
        boosted.update(0.02, MovementInput(stick: Vector2(1.0, 0.0)), arena);
      }
      expect(boosted.velocity.x, closeTo(expectedSpeed, 0.5));
      expect(
        boosted.velocity.x,
        greaterThan(GameConstants.playerMoveSpeed * 1.19),
      );
    });

    test(
      'emits turn dust when sharply reversing movement direction (>120 deg)',
      () {
        final arena = _openArena();
        final controller = MovementController(
          initialPosition: Vector2(360, 230),
        );

        for (var i = 0; i < 5; i++) {
          controller.update(0.015, MovementInput(stick: Vector2(1, 0)), arena);
        }

        final reversed = controller.update(
          0.016,
          MovementInput(stick: Vector2(-1, 0.1)),
          arena,
        );
        expect(reversed.emittedTurnDust, isTrue);
      },
    );

    test(
      'clamps rawDt = 0.25 to maxDt = 0.05 and never tunnels past walls',
      () {
        final arena = ArenaBounds(
          outerWidth: 720,
          outerHeight: 460,
          playableRect: const Rect.fromLTWH(40, 40, 640, 380),
          obstacles: const [Rect.fromLTWH(380, 120, 14, 220)],
        );
        final controller = MovementController(
          initialPosition: Vector2(365, 230),
        );

        final step = controller.update(
          0.25,
          MovementInput(stick: Vector2(1, 0), dashPressed: true),
          arena,
        );

        expect(step.startedDash, isTrue);
        // Must stop at left side of obstacle (380 - radius 10 = 370), never tunnel.
        expect(controller.position.x, closeTo(370.0, 1e-3));

        // Also verify open movement with rawDt=0.25 moves at most speed * 0.05.
        final openController = MovementController(
          initialPosition: Vector2(360, 230),
        );
        for (var i = 0; i < 5; i++) {
          openController.update(
            0.02,
            MovementInput(stick: Vector2(1, 0)),
            _openArena(),
          );
        }
        final before = openController.position.x;
        openController.update(
          0.25,
          MovementInput(stick: Vector2(1, 0)),
          _openArena(),
        );
        expect(
          openController.position.x - before,
          closeTo(GameConstants.playerMoveSpeed * GameConstants.maxDt, 1e-3),
        );
      },
    );
  });

  group('MovementController - Dash, Dash-Cancel, Dash-Kick & Ghosts', () {
    test('multi-charge dash scales 1 -> 2 -> 3 -> 4 and caps at 4', () {
      final c1 = MovementController();
      expect(c1.maxDashCharges, 1);
      expect(c1.dashCharges, 1);

      final c2 = MovementController(
        buildStats: const HeroBuildStats(baseDashCharges: 2),
      );
      expect(c2.maxDashCharges, 2);
      expect(c2.dashCharges, 2);

      final c3 = MovementController(
        buildStats: const HeroBuildStats(baseDashCharges: 2),
        boons: const [
          EquippedBoon(id: BoonId.ventoCeleste, rarity: BoonRarity.common),
        ],
      );
      expect(c3.maxDashCharges, 3);
      expect(c3.dashCharges, 3);

      // Cap at GameConstants.maxDashChargesCap (4) even with base 3 + duplicate Vento Celeste.
      final cCapped = MovementController(
        buildStats: const HeroBuildStats(baseDashCharges: 3),
        boons: const [
          EquippedBoon(id: BoonId.ventoCeleste, rarity: BoonRarity.epic),
          EquippedBoon(id: BoonId.ventoCeleste, rarity: BoonRarity.rare),
        ],
      );
      expect(cCapped.maxDashCharges, GameConstants.maxDashChargesCap);
      expect(cCapped.dashCharges, GameConstants.maxDashChargesCap);
    });

    test('dash travels ~76px in 0.15s with grace i-frames, 0.55s recharge, and 4 ghosts', () {
      final arena = _openArena();
      final controller = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithBeltNodes(250), // Black Belt (golden dash aura)
        buildStats: const HeroBuildStats(baseDashCharges: 2),
      );

      final start = controller.update(
        0.01,
        MovementInput(stick: Vector2(1, 0), dashPressed: true),
        arena,
      );
      expect(start.startedDash, isTrue);
      expect(controller.action, FighterAction.dash);
      expect(controller.isInvulnerable, isTrue);
      expect(controller.dashCharges, 1);

      for (var i = 0; i < 14; i++) {
        controller.update(0.01, MovementInput(stick: Vector2(1, 0)), arena);
      }

      // Total elapsed dash time == 0.15s.
      expect(
        controller.position.x - 200.0,
        closeTo(GameConstants.dashDistance, 0.5),
      );
      expect(controller.ghosts.length, GameConstants.dashGhostCount);
      expect(controller.ghosts.every((g) => g.golden), isTrue);

      // Still invulnerable during 0.04s grace tail after dash finishes.
      controller.update(0.02, MovementInput.idle(), arena);
      expect(controller.action, isNot(FighterAction.dash));
      expect(controller.isInvulnerable, isTrue);

      controller.update(0.03, MovementInput.idle(), arena);
      expect(controller.isInvulnerable, isFalse);

      // Recharge takes 0.55s total since dash spent charge (0.20s already elapsed).
      expect(controller.dashCharges, 1);
      expect(controller.dashRechargeProgress, greaterThan(0.0));
      expect(controller.dashRechargeProgress, lessThan(1.0));

      for (var i = 0; i < 10; i++) {
        controller.update(0.04, MovementInput.idle(), arena);
      }
      expect(controller.dashCharges, 2);
      expect(controller.dashRechargeProgress, closeTo(0.0, 1e-6));
    });

    test('dash-cancel immediately cancels kick1/kick2/kick3/special recovery into dash', () {
      final arena = _openArena();

      for (final targetAction in [
        FighterAction.kick1,
        FighterAction.kick2,
        FighterAction.kick3,
        FighterAction.special,
      ]) {
        final controller = MovementController(
          initialPosition: Vector2(360, 230),
          buildStats: const HeroBuildStats(baseDashCharges: 2),
        );

        void stepIdle(double total) {
          var remaining = total;
          while (remaining > 1e-9) {
            final dt = remaining > 0.04 ? 0.04 : remaining;
            controller.update(dt, MovementInput.idle(), arena);
            remaining -= dt;
          }
        }

        switch (targetAction) {
          case FighterAction.kick1:
            controller.update(0.01, MovementInput(kickPressed: true), arena);
            break;
          case FighterAction.kick2:
            controller.update(0.01, MovementInput(kickPressed: true), arena);
            stepIdle(0.19);
            controller.update(0.01, MovementInput(kickPressed: true), arena);
            break;
          case FighterAction.kick3:
            controller.update(0.01, MovementInput(kickPressed: true), arena);
            stepIdle(0.19);
            controller.update(0.01, MovementInput(kickPressed: true), arena);
            stepIdle(0.23);
            controller.update(0.01, MovementInput(kickPressed: true), arena);
            break;
          case FighterAction.special:
            controller.update(0.01, MovementInput(specialPressed: true), arena);
            break;
          default:
            fail('Unexpected action');
        }

        expect(controller.action, targetAction);
        // Move into recovery phase (0.17s elapsed across all 4 actions).
        stepIdle(0.16);
        expect(controller.action, targetAction);

        final cancel = controller.update(
          0.01,
          MovementInput(stick: Vector2(-1, 0), dashPressed: true),
          arena,
        );
        expect(cancel.startedDash, isTrue);
        expect(controller.action, FighterAction.dash);
      }
    });

    test(
      'dash-kick triggers in 2nd half of dash and within 0.12s post-dash',
      () {
        final arena = _openArena();

        // Case A: during 2nd half of dash.
        final during = MovementController(initialPosition: Vector2(200, 230));
        during.update(
          0.01,
          MovementInput(stick: Vector2(1, 0), dashPressed: true),
          arena,
        );
        during.update(0.05, MovementInput(stick: Vector2(1, 0)), arena);
        during.update(
          0.03,
          MovementInput(stick: Vector2(1, 0)),
          arena,
        ); // 0.09s
        expect(during.action, FighterAction.dash);

        final dashKickA = during.update(
          0.01,
          MovementInput(stick: Vector2(1, 0), kickPressed: true),
          arena,
        );
        expect(dashKickA.attackSwing, isNotNull);
        expect(dashKickA.attackSwing!.action, FighterAction.dashKick);
        expect(dashKickA.attackSwing!.isDashKick, isTrue);
        expect(dashKickA.attackSwing!.damageScale, greaterThanOrEqualTo(1.25));
        expect(during.action, FighterAction.dashKick);

        // Case B: within 0.12s post-dash.
        final after = MovementController(initialPosition: Vector2(200, 230));
        after.update(
          0.01,
          MovementInput(stick: Vector2(1, 0), dashPressed: true),
          arena,
        );
        for (var i = 0; i < 4; i++) {
          after.update(0.04, MovementInput.idle(), arena); // finishes at 0.15s
        }
        expect(after.action, isNot(FighterAction.dash));
        after.update(0.05, MovementInput.idle(), arena); // ~0.07s post-dash
        final dashKickB = after.update(
          0.01,
          MovementInput(kickPressed: true),
          arena,
        );
        expect(dashKickB.attackSwing, isNotNull);
        expect(dashKickB.attackSwing!.action, FighterAction.dashKick);
        expect(dashKickB.attackSwing!.isDashKick, isTrue);
        expect(dashKickB.attackSwing!.damageScale, greaterThanOrEqualTo(1.25));

        // Case C: after 0.12s window expires, regular kick1 fires instead.
        final expired = MovementController(initialPosition: Vector2(200, 230));
        expired.update(
          0.01,
          MovementInput(stick: Vector2(1, 0), dashPressed: true),
          arena,
        );
        for (var i = 0; i < 8; i++) {
          expired.update(0.04, MovementInput.idle(), arena); // 0.17s post-dash
        }
        final regularKick = expired.update(
          0.01,
          MovementInput(kickPressed: true),
          arena,
        );
        expect(regularKick.attackSwing!.action, FighterAction.kick1);
        expect(regularKick.attackSwing!.isDashKick, isFalse);
      },
    );
  });

  group('MovementController - buffering, soft aim, perfect dodge & combat kit', () {
    test('buffers kick pressed 0.10s before kick1 ends and fires kick2 automatically', () {
      final arena = _openArena();
      final controller = MovementController(initialPosition: Vector2(360, 230));

      final first = controller.update(
        0.01,
        MovementInput(kickPressed: true),
        arena,
      );
      expect(first.attackSwing?.action, FighterAction.kick1);

      // Advance to 0.10s before kick1 ends (0.20s total -> tap at t=0.10s).
      controller.update(0.05, MovementInput.idle(), arena);
      controller.update(0.04, MovementInput.idle(), arena);
      final buffered = controller.update(
        0.01,
        MovementInput(kickPressed: true),
        arena,
      );
      expect(buffered.attackSwing, isNull);
      expect(controller.action, FighterAction.kick1);

      // Step forward to completion -> kick2 should auto-fire.
      MovementStepResult? nextSwing;
      for (var i = 0; i < 12; i++) {
        final step = controller.update(0.01, MovementInput.idle(), arena);
        if (step.attackSwing != null) {
          nextSwing = step;
          break;
        }
      }
      expect(nextSwing, isNotNull);
      expect(nextSwing!.attackSwing!.action, FighterAction.kick2);
      expect(controller.action, FighterAction.kick2);
    });

    test('unavailable fury/dash/special/ki taps do not clobber buffered kick or block kickHeld chaining', () {
      final arena = _openArena();

      void stepIdle(MovementController controller, double total) {
        var remaining = total;
        while (remaining > 1e-9) {
          final dt = remaining > 0.04 ? 0.04 : remaining;
          controller.update(dt, MovementInput.idle(), arena);
          remaining -= dt;
        }
      }

      MovementController exhaustResources() {
        final controller = MovementController(
          initialPosition: Vector2(360, 230),
        );
        // Special (0.36s duration, 2.2s CD).
        controller.update(0.01, MovementInput(specialPressed: true), arena);
        stepIdle(controller, 0.36);
        // Ki #1 and #2 (0.18s each, 2.8s CD).
        controller.update(0.01, MovementInput(kiPressed: true), arena);
        stepIdle(controller, 0.18);
        controller.update(0.01, MovementInput(kiPressed: true), arena);
        stepIdle(controller, 0.18);
        // Dash (0.15s duration, 0.55s CD); step 0.29s past start so the
        // 0.12s post-dash dash-kick window has expired while >0.14s recharge remains.
        controller.update(
          0.01,
          MovementInput(stick: Vector2(1, 0), dashPressed: true),
          arena,
        );
        stepIdle(controller, 0.29);

        expect(controller.furyGauge, 0.0);
        expect(controller.dashCharges, 0);
        expect(controller.kiCharges, 0);
        expect(controller.specialCooldown, greaterThan(1.0));
        return controller;
      }

      // Case A: valid buffered kick2 survives taps on all 4 unavailable buttons.
      final buffered = exhaustResources();
      buffered.update(0.01, MovementInput(kickPressed: true), arena);
      expect(buffered.action, FighterAction.kick1);
      stepIdle(buffered, 0.06); // t = 0.07s inside kick1 (0.20s total)
      buffered.update(
        0.01,
        MovementInput(kickPressed: true),
        arena,
      ); // buffer kick2 (t=0.08s)

      buffered.update(
        0.01,
        MovementInput(dashPressed: true),
        arena,
      ); // ~0.16s recharge left
      buffered.update(0.01, MovementInput(furyPressed: true), arena);
      buffered.update(0.01, MovementInput(specialPressed: true), arena);
      buffered.update(0.01, MovementInput(kiPressed: true), arena);

      MovementStepResult? kick2Buffered;
      for (var i = 0; i < 12; i++) {
        final step = buffered.update(0.01, MovementInput.idle(), arena);
        if (step.attackSwing != null) {
          kick2Buffered = step;
          break;
        }
      }
      expect(kick2Buffered, isNotNull);
      expect(kick2Buffered!.attackSwing!.action, FighterAction.kick2);
      expect(buffered.action, FighterAction.kick2);

      // Case B: kickHeld auto-chaining is not blocked by unavailable button taps.
      final held = exhaustResources();
      held.update(
        0.01,
        MovementInput(kickPressed: true, kickHeld: true),
        arena,
      );
      expect(held.action, FighterAction.kick1);
      held.update(
        0.02,
        MovementInput(dashPressed: true, kickHeld: true),
        arena,
      );
      held.update(
        0.02,
        MovementInput(furyPressed: true, kickHeld: true),
        arena,
      );
      held.update(
        0.02,
        MovementInput(specialPressed: true, kickHeld: true),
        arena,
      );
      held.update(0.02, MovementInput(kiPressed: true, kickHeld: true), arena);

      MovementStepResult? kick2Held;
      for (var i = 0; i < 15; i++) {
        final step = held.update(0.01, MovementInput(kickHeld: true), arena);
        if (step.attackSwing != null) {
          kick2Held = step;
          break;
        }
      }
      expect(kick2Held, isNotNull);
      expect(kick2Held!.attackSwing!.action, FighterAction.kick2);
      expect(held.action, FighterAction.kick2);
    });

    test(
      'buffers kick pressed 0.12s before kick1 ends under rawDt = 0.05 frames',
      () {
        final arena = _openArena();
        final controller = MovementController(
          initialPosition: Vector2(360, 230),
        );

        final first = controller.update(
          0.05,
          MovementInput(kickPressed: true),
          arena,
        );
        expect(first.attackSwing?.action, FighterAction.kick1);

        // Advance to t = 0.08s (exactly 0.12s before kick1 finishes at 0.20s).
        controller.update(0.03, MovementInput.idle(), arena);
        expect(controller.action, FighterAction.kick1);

        // Tap kick on a 20 FPS (0.05s) frame; buffer must not decay on capture frame.
        final tap = controller.update(
          0.05,
          MovementInput(kickPressed: true),
          arena,
        );
        expect(tap.attackSwing, isNull); // t = 0.13s

        final mid = controller.update(0.05, MovementInput.idle(), arena);
        expect(mid.attackSwing, isNull); // t = 0.18s

        final end = controller.update(
          0.05,
          MovementInput.idle(),
          arena,
        ); // t = 0.23s >= 0.20s
        expect(end.attackSwing, isNotNull);
        expect(end.attackSwing!.action, FighterAction.kick2);
        expect(controller.action, FighterAction.kick2);
      },
    );

    test('soft aim assist nudges toward nearby enemy within 110px and +/-35 deg; opposite stick overrides', () {
      final arena = _openArena();
      final enemyDir = Vector2(cos(22 * pi / 180), sin(22 * pi / 180));
      final enemyPos = Vector2(360, 230) + enemyDir * 80.0;

      // Facing/stick straight right (0 deg), enemy at +22 deg within 110px.
      final assisted = MovementController(initialPosition: Vector2(360, 230));
      final assistedSwing = assisted.update(
        0.01,
        MovementInput(stick: Vector2(1, 0), kickPressed: true),
        arena,
        nearbyEnemyPositions: [enemyPos],
      );
      final dir = assistedSwing.attackSwing!.direction;
      expect(dir.y, greaterThan(0.1));
      expect(dir.dot(enemyDir), greaterThan(Vector2(1, 0).dot(enemyDir)));

      // Explicit stick pointing away (left) completely overrides soft aim.
      final overridden = MovementController(initialPosition: Vector2(360, 230));
      final overriddenSwing = overridden.update(
        0.01,
        MovementInput(stick: Vector2(-1, 0), kickPressed: true),
        arena,
        nearbyEnemyPositions: [enemyPos],
      );
      expect(overriddenSwing.attackSwing!.direction.x, closeTo(-1.0, 1e-4));
      expect(overriddenSwing.attackSwing!.direction.y, closeTo(0.0, 1e-4));

      // Enemy outside 110px range is ignored.
      final far = MovementController(initialPosition: Vector2(360, 230));
      final farSwing = far.update(
        0.01,
        MovementInput(stick: Vector2(1, 0), kickPressed: true),
        arena,
        nearbyEnemyPositions: [Vector2(360, 230) + enemyDir * 140.0],
      );
      expect(farSwing.attackSwing!.direction.x, closeTo(1.0, 1e-4));
      expect(farSwing.attackSwing!.direction.y, closeTo(0.0, 1e-4));
    });

    test('perfect dodge triggers slow-mo, fury (+Blue Belt bonus), debounce, and 1.2s counter buff', () {
      final arena = _openArena();
      // 50 unlocked nodes -> Blue Belt (+10% fury gain bonus).
      final blueMeta = _metaWithBeltNodes(50);
      final blueStats = ConstellationStatsResolver.resolve(blueMeta);
      final expectedFury =
          GameConstants.perfectDodgeFuryGain * blueStats.furyGainMultiplier;
      final expectedCounterScale =
          1.0 +
          GameConstants.counterDamageBonus +
          blueStats.counterDamageBonusExtra;
      final controller = MovementController(
        initialPosition: Vector2(200, 230),
        meta: blueMeta,
      );

      // Outside i-frames -> does nothing.
      expect(controller.checkPerfectDodge(Vector2(205, 230), 12), isFalse);
      expect(controller.slowMoTimer, 0.0);

      controller.update(
        0.01,
        MovementInput(stick: Vector2(1, 0), dashPressed: true),
        arena,
      );
      expect(controller.isInvulnerable, isTrue);

      final threat = controller.position + Vector2(6, 0);
      expect(controller.checkPerfectDodge(threat, 12), isTrue);
      expect(controller.slowMoTimer, closeTo(0.08, 1e-6));
      expect(controller.effectiveTimeScale, closeTo(0.25, 1e-6));
      expect(controller.furyGauge, closeTo(expectedFury, 1e-4));
      expect(controller.isPerfectDodgeCounterReady, isTrue);

      // Debounced per dash: second overlap in same dash does not trigger again.
      expect(controller.checkPerfectDodge(threat, 12), isFalse);
      expect(controller.furyGauge, closeTo(expectedFury, 1e-4));

      // Advance past dash so next kick is regular kick1 with counter buff active.
      for (var i = 0; i < 10; i++) {
        controller.update(0.04, MovementInput.idle(), arena);
      }
      expect(controller.slowMoTimer, closeTo(0.0, 1e-6));
      expect(controller.effectiveTimeScale, closeTo(1.0, 1e-6));
      expect(controller.isPerfectDodgeCounterReady, isTrue);

      final counterKick = controller.update(
        0.01,
        MovementInput(kickPressed: true),
        arena,
      );
      expect(counterKick.attackSwing!.isCounterEmpowered, isTrue);
      expect(
        counterKick.attackSwing!.damageScale,
        closeTo(expectedCounterScale, 1e-4),
      );
      expect(controller.isPerfectDodgeCounterReady, isFalse);
    });

    test('3-hit combo, Momdollyo special (2.2s CD, breaksGuard), Kihap ki (2-3 charges, 2.8s CD), and Fury at 100%', () {
      final arena = _openArena();
      final controller = MovementController(
        initialPosition: Vector2(360, 230),
        buildStats: const HeroBuildStats(
          maxKiCharges: 3,
          kiCooldownMultiplier: 0.8,
        ),
      );

      // 3-hit combo progression: kick1 -> kick2 -> kick3.
      final k1StartX = controller.position.x;
      final s1 = controller.update(
        0.01,
        MovementInput(stick: Vector2(1, 0), kickPressed: true),
        arena,
      );
      expect(s1.attackSwing!.action, FighterAction.kick1);
      for (var i = 0; i < 20; i++) {
        controller.update(0.01, MovementInput.idle(), arena);
      }
      expect(controller.position.x, greaterThan(k1StartX + 8.0));

      final s2 = controller.update(
        0.01,
        MovementInput(stick: Vector2(1, 0), kickPressed: true),
        arena,
      );
      expect(s2.attackSwing!.action, FighterAction.kick2);
      expect(s2.attackSwing!.arcRadians, closeTo(130 * pi / 180, 0.05));
      for (var i = 0; i < 24; i++) {
        controller.update(0.01, MovementInput.idle(), arena);
      }

      final s3 = controller.update(
        0.01,
        MovementInput(stick: Vector2(1, 0), kickPressed: true),
        arena,
      );
      expect(s3.attackSwing!.action, FighterAction.kick3);
      expect(s3.attackSwing!.knockback, greaterThan(s2.attackSwing!.knockback));
      expect(
        s3.attackSwing!.damageScale,
        greaterThan(s2.attackSwing!.damageScale),
      );
      for (var i = 0; i < 32; i++) {
        controller.update(0.01, MovementInput.idle(), arena);
      }

      // Momdollyo Special (360°, breaksGuard, 2.2s CD).
      final sp = controller.update(
        0.01,
        MovementInput(specialPressed: true),
        arena,
      );
      expect(sp.attackSwing!.action, FighterAction.special);
      expect(sp.attackSwing!.breaksGuard, isTrue);
      expect(sp.attackSwing!.arcRadians, closeTo(2 * pi, 1e-4));
      expect(
        controller.specialCooldown,
        closeTo(GameConstants.specialCooldown, 0.02),
      );

      // Cannot re-cast special while on cooldown.
      for (var i = 0; i < 10; i++) {
        controller.update(0.05, MovementInput.idle(), arena);
      }
      final spBlocked = controller.update(
        0.01,
        MovementInput(specialPressed: true),
        arena,
      );
      expect(spBlocked.attackSwing, isNull);

      // Kihap Ki (3 charges, 2.8 * 0.8 = 2.24s recharge).
      expect(controller.maxKiCharges, 3);
      expect(controller.kiCharges, 3);
      final ki = controller.update(
        0.01,
        MovementInput(stick: Vector2(0, 1), kiPressed: true),
        arena,
      );
      expect(ki.kiCast, isNotNull);
      expect(ki.kiCast!.direction.y, closeTo(1.0, 1e-4));
      expect(controller.kiCharges, 2);

      // Wait ~2.3s to verify recharge restored the charge.
      for (var i = 0; i < 47; i++) {
        controller.update(0.05, MovementInput.idle(), arena);
      }
      expect(controller.kiCharges, 3);
      expect(controller.specialCooldown, closeTo(0.0, 1e-6));

      // Fury requires 100.0 gauge.
      final furyBlocked = controller.update(
        0.01,
        MovementInput(furyPressed: true),
        arena,
      );
      expect(furyBlocked.triggeredFury, isFalse);

      controller.addFury(100.0);
      expect(controller.furyGauge, closeTo(100.0, 1e-6));
      final fury = controller.update(
        0.01,
        MovementInput(furyPressed: true),
        arena,
      );
      expect(fury.triggeredFury, isTrue);
      expect(fury.attackSwing!.action, FighterAction.fury);
      expect(fury.attackSwing!.breaksGuard, isTrue);
      expect(controller.isInvulnerable, isTrue);
      expect(controller.furyGauge, closeTo(0.0, 1e-6));
    });
  });

  group('MovementController v2.0 - 8 classes & exact passive contracts', () {
    test('mestreTaegeuk: +15% cadence, +25% counter bonus, kick3 +15% range', () {
      final arena = _openArena();
      final c = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.mestreTaegeuk),
      );

      // Faster kick1 duration: 0.20 / 1.15 ~= 0.1739s -> finishes by 0.18s.
      c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      for (var i = 0; i < 17; i++) {
        c.update(0.01, MovementInput.idle(), arena);
      }
      expect(c.action, FighterAction.idle);

      // Kick3 +15% range (48 * 1.15 = 55.2).
      final c2 = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.mestreTaegeuk),
      );
      c2.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      for (var i = 0; i < 20; i++) {
        c2.update(0.01, MovementInput.idle(), arena);
      }
      c2.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      for (var i = 0; i < 25; i++) {
        c2.update(0.01, MovementInput.idle(), arena);
      }
      final k3 = c2.update(
        0.01,
        MovementInput(stick: Vector2(1, 0), kickPressed: true),
        arena,
      );
      expect(k3.attackSwing!.action, FighterAction.kick3);
      expect(k3.attackSwing!.range, closeTo(48.0 * 1.15, 0.01));

      // Counter bonus +25% extra -> 1.0 + 0.50 + 0.25 = 1.75x on kick1.
      final c3 = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.mestreTaegeuk),
      );
      c3.update(0.01, MovementInput(stick: Vector2(1, 0), dashPressed: true), arena);
      expect(c3.checkPerfectDodge(c3.position + Vector2(4, 0), 12), isTrue);
      for (var i = 0; i < 10; i++) {
        c3.update(0.04, MovementInput.idle(), arena);
      }
      final counter = c3.update(0.01, MovementInput(kickPressed: true), arena);
      expect(counter.attackSwing!.isCounterEmpowered, isTrue);
      expect(counter.attackSwing!.damageScale, closeTo(1.75, 1e-4));
    });

    test('lutadorTrovao: +1 dash charge and +15% dash distance', () {
      final arena = _openArena();
      final c = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.lutadorTrovao),
      );
      expect(c.maxDashCharges, 2);
      c.update(0.01, MovementInput(stick: Vector2(1, 0), dashPressed: true), arena);
      for (var i = 0; i < 14; i++) {
        c.update(0.01, MovementInput(stick: Vector2(1, 0)), arena);
      }
      expect(c.position.x - 200.0, closeTo(GameConstants.dashDistance * 1.15, 0.6));
    });

    test('laminaHwarang: +28% range, +25 deg arc, -8% cadence', () {
      final arena = _openArena();
      final c = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.laminaHwarang),
      );
      final k1 = c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      expect(k1.attackSwing!.range, closeTo(40.0 * 1.28, 0.01));
      expect(k1.attackSwing!.arcRadians, closeTo((85.0 + 25.0) * pi / 180.0, 0.01));

      // Slower kick1 duration: 0.20 / 0.92 ~= 0.2174s -> still active at 0.20s.
      for (var i = 0; i < 20; i++) {
        c.update(0.01, MovementInput.idle(), arena);
      }
      expect(c.action, FighterAction.kick1);
    });

    test('dancarinoVento: Special +30% range/-20% CD and kick3 secondaryWindSwing', () {
      final arena = _openArena();
      final c = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.dancarinoVento),
      );

      final sp = c.update(0.01, MovementInput(specialPressed: true), arena);
      expect(sp.attackSwing!.range, closeTo(56.0 * 1.30, 0.01));
      expect(c.specialCooldown, closeTo(GameConstants.specialCooldown * 0.80, 0.02));

      // Wait for special cooldown and reach kick3.
      for (var i = 0; i < 40; i++) {
        c.update(0.05, MovementInput.idle(), arena);
      }
      final k1 = c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      expect(k1.secondaryWindSwing, isNull);
      for (var i = 0; i < 20; i++) {
        c.update(0.01, MovementInput.idle(), arena);
      }
      final k2 = c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      expect(k2.secondaryWindSwing, isNull);
      for (var i = 0; i < 24; i++) {
        c.update(0.01, MovementInput.idle(), arena);
      }
      final k3 = c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      expect(k3.attackSwing!.action, FighterAction.kick3);
      expect(k3.secondaryWindSwing, isNotNull);
      final wind = k3.secondaryWindSwing!;
      expect(wind.minRangeExclusive, closeTo(k3.attackSwing!.range, 1e-4));
      expect(wind.range, closeTo(k3.attackSwing!.range + 14.0, 1e-4));
      expect(wind.arcRadians, closeTo(60.0 * pi / 180.0, 1e-4));
      expect(wind.damageScale, closeTo(k3.attackSwing!.damageScale * 0.40, 1e-4));
    });

    test('invocadorKi: +1 Ki charge and -20% Ki recharge', () {
      final c = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.invocadorKi),
      );
      expect(c.maxKiCharges, 3);
      expect(c.kiRechargeDuration, closeTo(GameConstants.kiRechargeTime * 0.80, 1e-4));
    });

    test('sombraAdagas: +12% speed, +20% cadence, -10% range, 0.2375s Perfect Dodge window', () {
      final arena = _openArena();
      final c = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.sombraAdagas),
      );
      expect(c.moveSpeed, closeTo(GameConstants.playerMoveSpeed * 1.12, 0.2));

      final k1 = c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      expect(k1.attackSwing!.range, closeTo(40.0 * 0.90, 0.01));
      // Duration 0.20 / 1.20 ~= 0.1667s -> finished by 0.17s.
      for (var i = 0; i < 17; i++) {
        c.update(0.01, MovementInput.idle(), arena);
      }
      expect(c.action, FighterAction.idle);

      // Dash 0.15s + grace 0.0875s = 0.2375s total Perfect Dodge window.
      c.update(0.01, MovementInput(stick: Vector2(1, 0), dashPressed: true), arena);
      for (var i = 0; i < 14; i++) {
        c.update(0.01, MovementInput(stick: Vector2(1, 0)), arena);
      }
      expect(c.action, isNot(FighterAction.dash));
      // 0.07s post-dash -> still in grace i-frames (0.0875s grace).
      for (var i = 0; i < 7; i++) {
        c.update(0.01, MovementInput.idle(), arena);
      }
      expect(c.isInvulnerable, isTrue);
      // 0.095s post-dash -> expired.
      c.update(0.025, MovementInput.idle(), arena);
      expect(c.isInvulnerable, isFalse);
    });

    test('mongeBastao: +32% range and +35% knockback', () {
      final arena = _openArena();
      final c = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.mongeBastao),
      );
      final k1 = c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      expect(k1.attackSwing!.range, closeTo(40.0 * 1.32, 0.01));
      expect(k1.attackSwing!.knockback, closeTo(115.0 * 1.35, 0.01));
    });

    test('guardiaoFerro: kick3 breaksGuard == true', () {
      final arena = _openArena();
      final c = MovementController(
        initialPosition: Vector2(200, 230),
        meta: _metaWithClass(HeroClassId.guardiaoFerro),
      );
      final k1 = c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      expect(k1.attackSwing!.breaksGuard, isFalse);
      for (var i = 0; i < 20; i++) {
        c.update(0.01, MovementInput.idle(), arena);
      }
      c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      for (var i = 0; i < 24; i++) {
        c.update(0.01, MovementInput.idle(), arena);
      }
      final k3 = c.update(0.01, MovementInput(stick: Vector2(1, 0), kickPressed: true), arena);
      expect(k3.attackSwing!.action, FighterAction.kick3);
      expect(k3.attackSwing!.breaksGuard, isTrue);
    });
  });
}
