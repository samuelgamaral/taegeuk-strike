import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/core/constants.dart';
import 'package:taegeuk_strike/models/run_state.dart';
import 'package:taegeuk_strike/simulation/arena_geometry.dart';

bool _circleOverlapsRect(Vector2 center, double radius, Rect rect) {
  final cx = center.x.clamp(rect.left, rect.right);
  final cy = center.y.clamp(rect.top, rect.bottom);
  final dx = center.x - cx;
  final dy = center.y - cy;
  return (dx * dx + dy * dy) < (radius * radius - 1e-4);
}

void main() {
  group('ArenaLayouts', () {
    test(
      'every biome and boss room satisfies minimum 680x420 outer bounds',
      () {
        for (final biome in Biome.values) {
          for (final isBoss in [false, true]) {
            final layout = ArenaLayouts.forBiome(biome, isBossRoom: isBoss);
            expect(
              layout.outerWidth,
              greaterThanOrEqualTo(GameConstants.minArenaWidth),
              reason: '$biome (boss=$isBoss) outerWidth must be >= 680',
            );
            expect(
              layout.outerHeight,
              greaterThanOrEqualTo(GameConstants.minArenaHeight),
              reason: '$biome (boss=$isBoss) outerHeight must be >= 420',
            );

            final playable = layout.playableRect;
            expect(playable.left, greaterThan(0));
            expect(playable.top, greaterThan(0));
            expect(playable.right, lessThan(layout.outerWidth));
            expect(playable.bottom, lessThan(layout.outerHeight));

            for (final obstacle in layout.obstacles) {
              expect(
                playable.contains(obstacle.topLeft) &&
                    playable.contains(obstacle.bottomRight),
                isTrue,
                reason: 'Obstacle $obstacle must sit within $playable',
              );
            }

            for (final hazard in layout.floorHazards) {
              expect(
                playable.contains(hazard.topLeft) &&
                    playable.contains(hazard.bottomRight),
                isTrue,
                reason: 'Floor hazard $hazard must sit within $playable',
              );
            }

            // Center spawn point must be unobstructed for player radius 10.
            final center = Vector2(playable.center.dx, playable.center.dy);
            for (final obstacle in layout.obstacles) {
              expect(
                _circleOverlapsRect(center, 10.0, obstacle),
                isFalse,
                reason: '$biome (boss=$isBoss) center spawn overlaps $obstacle',
              );
            }
          }
        }
      },
    );
  });

  group('ArenaGeometry.resolveCircleMove', () {
    const playable = Rect.fromLTWH(100, 100, 480, 240);
    final pillar = const Rect.fromLTWH(320, 200, 40, 40);
    final bounds = ArenaBounds(
      outerWidth: 680,
      outerHeight: 440,
      playableRect: playable,
      obstacles: [pillar],
    );

    test('moves freely inside open playable area with no wall hit', () {
      final result = ArenaGeometry.resolveCircleMove(
        from: Vector2(200, 200),
        delta: Vector2(25, -15),
        radius: 10,
        bounds: bounds,
      );

      expect(result.hitWall, isFalse);
      expect(result.wallNormal.length, closeTo(0.0, 1e-6));
      expect(result.position.x, closeTo(225, 1e-6));
      expect(result.position.y, closeTo(185, 1e-6));
    });

    test('slides smoothly diagonally along left wall with valid normal', () {
      final result = ArenaGeometry.resolveCircleMove(
        from: Vector2(120, 200),
        delta: Vector2(-40, 30),
        radius: 10,
        bounds: bounds,
      );

      expect(result.hitWall, isTrue);
      expect(result.position.x, closeTo(playable.left + 10, 1e-5));
      expect(result.position.y, closeTo(230, 1e-5));
      expect(result.wallNormal.x, closeTo(1.0, 1e-5));
      expect(result.wallNormal.y, closeTo(0.0, 1e-5));
      expect(result.wallNormal.length, closeTo(1.0, 1e-5));
    });

    test(
      'clamps extreme dash delta inside playable corners without exiting',
      () {
        final result = ArenaGeometry.resolveCircleMove(
          from: Vector2(560, 320),
          delta: Vector2(250, 200),
          radius: 10,
          bounds: bounds,
        );

        expect(result.hitWall, isTrue);
        expect(result.position.x, closeTo(playable.right - 10, 1e-5));
        expect(result.position.y, closeTo(playable.bottom - 10, 1e-5));
        expect(result.wallNormal.length, closeTo(1.0, 1e-5));
        expect(result.wallNormal.x, lessThan(0));
        expect(result.wallNormal.y, lessThan(0));
      },
    );

    test(
      'slides smoothly around pillar corner without snagging or penetrating',
      () {
        // Approach top-left corner (320, 200) on the upper arc -> glides over top.
        final overTop = ArenaGeometry.resolveCircleMove(
          from: Vector2(310, 191),
          delta: Vector2(25, 10),
          radius: 10,
          bounds: bounds,
        );

        expect(overTop.hitWall, isTrue);
        expect(overTop.wallNormal.length, closeTo(1.0, 1e-4));
        expect(_circleOverlapsRect(overTop.position, 10, pillar), isFalse);
        expect(overTop.position.x, greaterThan(320));
        expect(overTop.position.y, closeTo(pillar.top - 10, 1e-3));

        // Approach slightly lower -> glides down along the left face without snagging.
        final downSide = ArenaGeometry.resolveCircleMove(
          from: Vector2(305, 194),
          delta: Vector2(30, 20),
          radius: 10,
          bounds: bounds,
        );

        expect(downSide.hitWall, isTrue);
        expect(downSide.wallNormal.length, closeTo(1.0, 1e-4));
        expect(_circleOverlapsRect(downSide.position, 10, pillar), isFalse);
        expect(downSide.position.x, closeTo(pillar.left - 10, 1e-3));
        expect(downSide.position.y, greaterThan(210.0));
        expect(downSide.position.y, lessThanOrEqualTo(214.0));
      },
    );

    test('cannot tunnel through thin pillar during huge single-step dash', () {
      final thinWall = const Rect.fromLTWH(250, 120, 12, 200);
      final thinBounds = ArenaBounds(
        outerWidth: 680,
        outerHeight: 440,
        playableRect: playable,
        obstacles: [thinWall],
      );

      final result = ArenaGeometry.resolveCircleMove(
        from: Vector2(220, 220),
        delta: Vector2(120, 0),
        radius: 10,
        bounds: thinBounds,
      );

      expect(result.hitWall, isTrue);
      expect(result.position.x, closeTo(thinWall.left - 10, 1e-4));
      expect(result.wallNormal.x, closeTo(-1.0, 1e-4));
      expect(result.wallNormal.y, closeTo(0.0, 1e-4));
    });

    test('resolves a circle spawned completely inside an obstacle outward', () {
      final result = ArenaGeometry.resolveCircleMove(
        from: Vector2(326, 220),
        delta: Vector2.zero(),
        radius: 10,
        bounds: bounds,
      );

      expect(result.hitWall, isTrue);
      expect(result.wallNormal.length, closeTo(1.0, 1e-4));
      expect(_circleOverlapsRect(result.position, 10, pillar), isFalse);
      expect(result.position.x, closeTo(pillar.left - 10, 1e-4));
    });

    test('sliding along pillar face preserves tangential movement', () {
      final result = ArenaGeometry.resolveCircleMove(
        from: Vector2(310, 205),
        delta: Vector2(20, 25),
        radius: 10,
        bounds: bounds,
      );

      expect(result.hitWall, isTrue);
      expect(result.position.x, closeTo(pillar.left - 10, 1e-4));
      expect(result.position.y, closeTo(230, 1e-4));
      expect(result.wallNormal.x, closeTo(-1.0, 1e-4));
      expect(result.wallNormal.y, closeTo(0.0, 1e-4));
      expect(_circleOverlapsRect(result.position, 10, pillar), isFalse);
    });
  });
}
