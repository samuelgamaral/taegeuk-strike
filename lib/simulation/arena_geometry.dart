import 'dart:math';

import 'package:flame/extensions.dart';

import '../core/constants.dart';
import '../models/run_state.dart';

/// Spatial dimensions, playable interior bounds, solid pillars/obstacles, and
/// floor hazard rectangles for a single room arena.
///
/// Outer dimensions always cover at least [GameConstants.minArenaWidth] ×
/// [GameConstants.minArenaHeight] logical pixels so 21:9 screens never expose
/// empty void around the architectural frame.
class ArenaBounds {
  ArenaBounds({
    required this.outerWidth,
    required this.outerHeight,
    required this.playableRect,
    List<Rect> obstacles = const [],
    List<Rect> floorHazards = const [],
  })  : assert(
          outerWidth >= GameConstants.minArenaWidth,
          'outerWidth must be >= ${GameConstants.minArenaWidth}',
        ),
        assert(
          outerHeight >= GameConstants.minArenaHeight,
          'outerHeight must be >= ${GameConstants.minArenaHeight}',
        ),
        obstacles = List.unmodifiable(obstacles),
        floorHazards = List.unmodifiable(floorHazards);

  final double outerWidth;
  final double outerHeight;
  final Rect playableRect;
  final List<Rect> obstacles;
  final List<Rect> floorHazards;

  Vector2 get center => Vector2(playableRect.center.dx, playableRect.center.dy);
}

/// Result of resolving a circular actor's movement against arena bounds and
/// solid AABB obstacles.
class MoveResolution {
  const MoveResolution({
    required this.position,
    required this.hitWall,
    required this.wallNormal,
  });

  final Vector2 position;
  final bool hitWall;
  final Vector2 wallNormal;
}

/// Curated Korean architectural arena layouts for the Dojang hub and 3 biome
/// acts, ensuring generous dash lanes, wall-slam pillars, and unobstructed
/// center spawn points.
abstract final class ArenaLayouts {
  static ArenaBounds forBiome(Biome biome, {bool isBossRoom = false}) {
    switch (biome) {
      case Biome.dojang:
        return ArenaBounds(
          outerWidth: 700,
          outerHeight: 440,
          playableRect: const Rect.fromLTWH(130, 95, 440, 250),
        );

      case Biome.hanokCourtyard:
        if (isBossRoom) {
          // Sala 3 Mini-Chefe (Guarda Real de Lança): wide center for lance
          // charges with 4 corner-inset crimson pillars for wall-slams.
          return ArenaBounds(
            outerWidth: 740,
            outerHeight: 450,
            playableRect: const Rect.fromLTWH(110, 85, 520, 280),
            obstacles: const [
              Rect.fromLTWH(182, 132, 28, 28),
              Rect.fromLTWH(530, 132, 28, 28),
              Rect.fromLTWH(182, 290, 28, 28),
              Rect.fromLTWH(530, 290, 28, 28),
            ],
          );
        }
        return ArenaBounds(
          outerWidth: 720,
          outerHeight: 440,
          playableRect: const Rect.fromLTWH(120, 88, 480, 264),
          obstacles: const [
            Rect.fromLTWH(210, 206, 28, 28),
            Rect.fromLTWH(482, 206, 28, 28),
          ],
        );

      case Biome.bambooForest:
        if (isBossRoom) {
          return ArenaBounds(
            outerWidth: 760,
            outerHeight: 460,
            playableRect: const Rect.fromLTWH(110, 86, 540, 288),
            obstacles: const [
              Rect.fromLTWH(192, 146, 30, 30),
              Rect.fromLTWH(538, 284, 30, 30),
            ],
            floorHazards: const [
              Rect.fromLTWH(494, 136, 64, 32),
              Rect.fromLTWH(202, 292, 64, 32),
            ],
          );
        }
        return ArenaBounds(
          outerWidth: 740,
          outerHeight: 450,
          playableRect: const Rect.fromLTWH(115, 88, 510, 274),
          obstacles: const [
            Rect.fromLTWH(215, 148, 30, 30),
            Rect.fromLTWH(495, 272, 30, 30),
          ],
          floorHazards: const [
            Rect.fromLTWH(470, 142, 68, 32),
            Rect.fromLTWH(202, 276, 68, 32),
          ],
        );

      case Biome.mountainTemple:
        if (isBossRoom) {
          // Sala 9 Chefe Final (Grão-Mestre Baekho): grand slate temple with
          // unobstructed Taegeuk center and 4 brazier corner pillars.
          return ArenaBounds(
            outerWidth: 780,
            outerHeight: 480,
            playableRect: const Rect.fromLTWH(100, 82, 580, 316),
            obstacles: const [
              Rect.fromLTWH(174, 134, 28, 28),
              Rect.fromLTWH(578, 134, 28, 28),
              Rect.fromLTWH(174, 318, 28, 28),
              Rect.fromLTWH(578, 318, 28, 28),
            ],
          );
        }
        return ArenaBounds(
          outerWidth: 760,
          outerHeight: 460,
          playableRect: const Rect.fromLTWH(110, 86, 540, 288),
          obstacles: const [
            Rect.fromLTWH(196, 140, 28, 28),
            Rect.fromLTWH(536, 140, 28, 28),
            Rect.fromLTWH(196, 292, 28, 28),
            Rect.fromLTWH(536, 292, 28, 28),
          ],
          floorHazards: const [
            Rect.fromLTWH(340, 118, 80, 28),
            Rect.fromLTWH(340, 314, 80, 28),
          ],
        );
    }
  }
}

/// Sub-stepped circle-vs-bounds and circle-vs-AABB collision solver that slides
/// smoothly along walls and rounded pillar corners without tunneling or snagging.
abstract final class ArenaGeometry {
  static const double _epsilon = 1e-8;
  static const int _relaxationPasses = 2;

  static MoveResolution resolveCircleMove({
    required Vector2 from,
    required Vector2 delta,
    required double radius,
    required ArenaBounds bounds,
  }) {
    final safeRadius = max(0.0, radius);
    var posX = from.x.isFinite ? from.x : bounds.playableRect.center.dx;
    var posY = from.y.isFinite ? from.y : bounds.playableRect.center.dy;
    final dxTotal = delta.x.isFinite ? delta.x : 0.0;
    final dyTotal = delta.y.isFinite ? delta.y : 0.0;

    final distance = sqrt(dxTotal * dxTotal + dyTotal * dyTotal);
    final maxStep = max(2.0, safeRadius * 0.45);
    final steps = distance <= 0.0 ? 1 : max(1, (distance / maxStep).ceil());
    final stepX = dxTotal / steps;
    final stepY = dyTotal / steps;

    var hitWall = false;
    var normalSumX = 0.0;
    var normalSumY = 0.0;
    var lastNormalX = 0.0;
    var lastNormalY = 0.0;

    void recordContact(double nx, double ny) {
      hitWall = true;
      normalSumX += nx;
      normalSumY += ny;
      lastNormalX = nx;
      lastNormalY = ny;
    }

    void clampPlayable() {
      final playable = bounds.playableRect;
      final minX = playable.left + safeRadius;
      final maxX = playable.right - safeRadius;
      final minY = playable.top + safeRadius;
      final maxY = playable.bottom - safeRadius;

      if (minX > maxX) {
        final midX = (playable.left + playable.right) * 0.5;
        if ((posX - midX).abs() > _epsilon) {
          recordContact(posX < midX ? 1.0 : -1.0, 0.0);
        }
        posX = midX;
      } else if (posX < minX) {
        posX = minX;
        recordContact(1.0, 0.0);
      } else if (posX > maxX) {
        posX = maxX;
        recordContact(-1.0, 0.0);
      }

      if (minY > maxY) {
        final midY = (playable.top + playable.bottom) * 0.5;
        if ((posY - midY).abs() > _epsilon) {
          recordContact(0.0, posY < midY ? 1.0 : -1.0);
        }
        posY = midY;
      } else if (posY < minY) {
        posY = minY;
        recordContact(0.0, 1.0);
      } else if (posY > maxY) {
        posY = maxY;
        recordContact(0.0, -1.0);
      }
    }

    for (var s = 0; s < steps; s++) {
      posX += stepX;
      posY += stepY;

      for (var pass = 0; pass < _relaxationPasses; pass++) {
        // Resolve against solid AABB obstacles using closest-point separation
        // so corners deflect smoothly along the radial outward normal.
        for (final rect in bounds.obstacles) {
          final cx = posX.clamp(rect.left, rect.right);
          final cy = posY.clamp(rect.top, rect.bottom);
          final dx = posX - cx;
          final dy = posY - cy;
          final distSq = dx * dx + dy * dy;

          if (distSq > _epsilon && distSq < safeRadius * safeRadius) {
            final dist = sqrt(distSq);
            final nx = dx / dist;
            final ny = dy / dist;
            final overlap = safeRadius - dist;
            posX += nx * overlap;
            posY += ny * overlap;
            recordContact(nx, ny);
          } else if (distSq <= _epsilon) {
            // Circle center lies inside (or on) the obstacle: push out through
            // the shallowest cardinal face.
            final penLeft = (posX - rect.left).abs();
            final penRight = (rect.right - posX).abs();
            final penTop = (posY - rect.top).abs();
            final penBottom = (rect.bottom - posY).abs();
            final minPen = min(min(penLeft, penRight), min(penTop, penBottom));

            if (minPen == penLeft) {
              posX = rect.left - safeRadius;
              recordContact(-1.0, 0.0);
            } else if (minPen == penRight) {
              posX = rect.right + safeRadius;
              recordContact(1.0, 0.0);
            } else if (minPen == penTop) {
              posY = rect.top - safeRadius;
              recordContact(0.0, -1.0);
            } else {
              posY = rect.bottom + safeRadius;
              recordContact(0.0, 1.0);
            }
          }
        }

        // Clamp against playableRect last so the circle can never leave bounds.
        clampPlayable();
      }
    }

    // Final guarantee against playable bounds.
    clampPlayable();

    final wallNormal = _resolveNormal(
      hitWall: hitWall,
      sumX: normalSumX,
      sumY: normalSumY,
      fallbackX: lastNormalX,
      fallbackY: lastNormalY,
    );

    return MoveResolution(
      position: Vector2(posX, posY),
      hitWall: hitWall,
      wallNormal: wallNormal,
    );
  }

  static Vector2 _resolveNormal({
    required bool hitWall,
    required double sumX,
    required double sumY,
    required double fallbackX,
    required double fallbackY,
  }) {
    if (!hitWall) return Vector2.zero();

    final sumLenSq = sumX * sumX + sumY * sumY;
    if (sumLenSq > _epsilon) {
      final invLen = 1.0 / sqrt(sumLenSq);
      return Vector2(sumX * invLen, sumY * invLen);
    }
    return Vector2(fallbackX, fallbackY);
  }
}
