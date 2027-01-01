import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flutter/painting.dart'
    show FontWeight, TextDirection, TextPainter, TextSpan, TextStyle;

import '../../core/constants.dart';
import '../../simulation/combat_engine.dart';
import 'arena_renderer.dart';

/// Active player *Kihap* projectile.
class KiProjectile {
  KiProjectile({
    required Vector2 position,
    required Vector2 velocity,
    this.radius = 8.0,
    this.life = 1.6,
    this.remainingPierces = 0,
  }) : position = position.clone(),
       velocity = velocity.clone();

  Vector2 position;
  Vector2 velocity;
  final double radius;
  double life;
  int remainingPierces;
  final Set<String> hitIds = {};
}

/// Active enemy projectile (spirit arrows, crescent kicks, Trigram cross-waves).
class EnemyProjectile {
  EnemyProjectile({
    required Vector2 position,
    required Vector2 velocity,
    required this.radius,
    required this.damage,
    required this.color,
    this.life = 2.5,
  }) : position = position.clone(),
       velocity = velocity.clone();

  Vector2 position;
  Vector2 velocity;
  final double radius;
  final int damage;
  final Color color;
  double life;
}

/// Floating pixel-crisp damage numbers and combat status popups.
class FloatingDamageText {
  FloatingDamageText({
    required this.text,
    required Vector2 position,
    required this.color,
    this.scale = 1.0,
    this.maxLife = 0.65,
  }) : position = position.clone();

  final String text;
  Vector2 position;
  final Color color;
  final double scale;
  final double maxLife;
  double age = 0.0;

  bool get isExpired => age >= maxLife;
}

/// Lightweight square pixel particle for hits, embers, petals, leaves, and dust.
class BurstParticle {
  BurstParticle({
    required Vector2 position,
    required Vector2 velocity,
    required this.color,
    this.size = 2.0,
    this.maxLife = 0.45,
    this.gravity = 0.0,
  }) : position = position.clone(),
       velocity = velocity.clone();

  Vector2 position;
  Vector2 velocity;
  final Color color;
  final double size;
  final double maxLife;
  final double gravity;
  double age = 0.0;

  bool get isExpired => age >= maxLife;
}

/// Crescent kick / special / fury / weapon arc VFX synchronized with melee swings.
class SlashArcVfx {
  SlashArcVfx({
    required Vector2 origin,
    required this.angle,
    required this.arcRadians,
    required this.radius,
    required this.color,
    this.secondaryColor,
    this.strokeWidth = 3.0,
    this.isCrescent = false,
    this.maxLife = 0.16,
  }) : origin = origin.clone();

  final Vector2 origin;
  final double angle;
  final double arcRadians;
  final double radius;
  final Color color;
  final Color? secondaryColor;
  final double strokeWidth;
  final bool isCrescent;
  final double maxLife;
  double age = 0.0;

  bool get isExpired => age >= maxLife;
}

/// Expanding shockwave ring for Special/Ki Boons, Fury, and Perfect Dodge.
class ExpandingRingVfx {
  ExpandingRingVfx({
    required Vector2 origin,
    required this.startRadius,
    required this.endRadius,
    required this.color,
    this.maxLife = 0.30,
    this.strokeWidth = 2.4,
  }) : origin = origin.clone();

  final Vector2 origin;
  final double startRadius;
  final double endRadius;
  final Color color;
  final double maxLife;
  final double strokeWidth;
  double age = 0.0;

  bool get isExpired => age >= maxLife;
}

/// Jagged lightning line for Geon *Chute Relâmpago* and *Passo do Trovão*.
class LightningBoltVfx {
  LightningBoltVfx({
    required Vector2 from,
    required Vector2 to,
    this.color = GameConstants.imperialGold,
    this.maxLife = 0.14,
  }) : from = from.clone(),
       to = to.clone();

  final Vector2 from;
  final Vector2 to;
  final Color color;
  final double maxLife;
  double age = 0.0;

  bool get isExpired => age >= maxLife;
}

/// Ground elemental hazard wake renderer (ember trails / frost wakes).
class GroundHazardsRenderer extends Component {
  GroundHazardsRenderer({required this.getHazards}) : super(priority: -600);

  final List<HazardZone> Function() getHazards;
  double _time = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    for (final zone in getHazards()) {
      final fade = (zone.remainingTime / 0.8).clamp(0.0, 1.0);
      final pulse = 0.90 + 0.10 * sin(_time * 12.0 + zone.position.x);
      final r = zone.radius * pulse;
      final fillColor = zone.kind == HazardKind.ember
          ? const Color(0xFFFF5A1F)
          : const Color(0xFF4CC9F0);
      canvas.drawCircle(
        Offset(zone.position.x, zone.position.y),
        r,
        Paint()..color = fillColor.withValues(alpha: 0.25 * fade),
      );
      canvas.drawCircle(
        Offset(zone.position.x, zone.position.y),
        r,
        Paint()
          ..color = fillColor.withValues(alpha: 0.60 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }
}

/// Renders projectiles, slash arcs, lightning bolts, shockwave rings, pixel
/// particles, and crisp floating damage popups above Y-sorted entities.
class VfxAndProjectileRenderer extends Component {
  VfxAndProjectileRenderer({
    required this.atlas,
    required this.getKiProjectiles,
    required this.getEnemyProjectiles,
    required this.getFloatingTexts,
    required this.getParticles,
    required this.getSlashes,
    required this.getRings,
    required this.getBolts,
  }) : super(priority: 5000);

  final PixelAtlas? atlas;
  final List<KiProjectile> Function() getKiProjectiles;
  final List<EnemyProjectile> Function() getEnemyProjectiles;
  final List<FloatingDamageText> Function() getFloatingTexts;
  final List<BurstParticle> Function() getParticles;
  final List<SlashArcVfx> Function() getSlashes;
  final List<ExpandingRingVfx> Function() getRings;
  final List<LightningBoltVfx> Function() getBolts;

  double _time = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // 1. Expanding shockwave rings.
    for (final ring in getRings()) {
      final t = (ring.age / ring.maxLife).clamp(0.0, 1.0);
      final r = ring.startRadius + (ring.endRadius - ring.startRadius) * t;
      canvas.drawCircle(
        Offset(ring.origin.x, ring.origin.y),
        r,
        Paint()
          ..color = ring.color.withValues(alpha: (1.0 - t) * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(0.8, ring.strokeWidth * (1.0 - t * 0.5)),
      );
    }

    // 2. Melee crescent / weapon slash arcs.
    for (final slash in getSlashes()) {
      final t = (slash.age / slash.maxLife).clamp(0.0, 1.0);
      final rect = Rect.fromCenter(
        center: Offset(slash.origin.x, slash.origin.y - 8),
        width: slash.radius * 2.0,
        height: slash.radius * 1.8,
      );
      final outerWidth = slash.strokeWidth * (slash.isCrescent ? 2.2 : 1.9);
      canvas.drawArc(
        rect,
        slash.angle - slash.arcRadians * 0.5,
        slash.arcRadians,
        false,
        Paint()
          ..color = slash.color.withValues(alpha: (1.0 - t) * 0.90)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.5, outerWidth * (1.0 - t))
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        rect.deflate(slash.isCrescent ? 4.0 : 3.0),
        slash.angle - slash.arcRadians * 0.42,
        slash.arcRadians * 0.84,
        false,
        Paint()
          ..color = (slash.secondaryColor ?? GameConstants.dobokWhite)
              .withValues(alpha: (1.0 - t) * 0.82)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.0, (slash.strokeWidth * 0.85) * (1.0 - t)),
      );
    }

    // 3. Lightning bolts.
    for (final bolt in getBolts()) {
      final t = (bolt.age / bolt.maxLife).clamp(0.0, 1.0);
      final mid = (bolt.from + bolt.to) * 0.5;
      final dir = bolt.to - bolt.from;
      final perp = Vector2(-dir.y, dir.x);
      if (perp.length2 > 1e-4) perp.normalize();
      final jitter = sin(_time * 90.0 + bolt.from.x) * 6.0;
      final p1 = Offset(mid.x + perp.x * jitter, mid.y + perp.y * jitter);
      final path = Path()
        ..moveTo(bolt.from.x, bolt.from.y)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(bolt.to.x, bolt.to.y);
      canvas.drawPath(
        path,
        Paint()
          ..color = bolt.color.withValues(alpha: 1.0 - t)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = GameConstants.dobokWhite.withValues(alpha: (1.0 - t) * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );
    }

    // 4. Player *Kihap* projectiles.
    final kiFrame = atlas?.region(
      ((_time * 12.0).floor().isEven) ? 'proj_ki_0' : 'proj_ki_1',
    );
    for (final proj in getKiProjectiles()) {
      if (kiFrame != null) {
        final angle = atan2(proj.velocity.y, proj.velocity.x);
        canvas.save();
        canvas.translate(proj.position.x, proj.position.y - 6);
        canvas.rotate(angle);
        kiFrame.drawInRect(canvas, const Rect.fromLTWH(-8, -8, 16, 16));
        canvas.restore();
      } else {
        canvas.drawCircle(
          Offset(proj.position.x, proj.position.y - 6),
          proj.radius,
          Paint()..color = GameConstants.royalBlue,
        );
      }
    }

    // 5. Enemy projectiles.
    final arrowFrame = atlas?.region('proj_arrow');
    final waveRed = atlas?.region('proj_wave_red');
    final waveBlue = atlas?.region('proj_wave_blue');
    for (final proj in getEnemyProjectiles()) {
      final isArrow = proj.radius <= 6.0;
      final sprite = isArrow
          ? arrowFrame
          : (proj.color == GameConstants.royalBlue ? waveBlue : waveRed);
      if (sprite != null) {
        final angle = atan2(proj.velocity.y, proj.velocity.x);
        canvas.save();
        canvas.translate(proj.position.x, proj.position.y - 6);
        canvas.rotate(angle);
        sprite.drawInRect(
          canvas,
          const Rect.fromLTWH(-8, -8, 16, 16),
          tint:
              proj.color == GameConstants.imperialGold ||
                  proj.color == GameConstants.dancheongJade
              ? proj.color
              : null,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(
          Offset(proj.position.x, proj.position.y - 6),
          proj.radius,
          Paint()..color = proj.color,
        );
      }
    }

    // 6. Pixel particles (snapped to whole world coordinates).
    for (final pt in getParticles()) {
      final t = (pt.age / pt.maxLife).clamp(0.0, 1.0);
      final px = pt.position.x.roundToDouble();
      final py = pt.position.y.roundToDouble();
      canvas.drawRect(
        Rect.fromLTWH(px, py, pt.size, pt.size),
        Paint()..color = pt.color.withValues(alpha: 1.0 - t),
      );
    }

    // 7. Floating damage numbers & status popups.
    for (final txt in getFloatingTexts()) {
      final t = (txt.age / txt.maxLife).clamp(0.0, 1.0);
      final alpha = (1.0 - t * t).clamp(0.0, 1.0);
      final painter = TextPainter(
        text: TextSpan(
          text: txt.text,
          style: TextStyle(
            color: txt.color.withValues(alpha: alpha),
            fontSize: 8.5 * txt.scale,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final shadowPainter = TextPainter(
        text: TextSpan(
          text: txt.text,
          style: TextStyle(
            color: GameConstants.inkBlack.withValues(alpha: alpha * 0.85),
            fontSize: 8.5 * txt.scale,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final ox = txt.position.x - painter.width * 0.5;
      final oy = txt.position.y - painter.height * 0.5;
      shadowPainter.paint(canvas, Offset(ox + 0.8, oy + 0.8));
      painter.paint(canvas, Offset(ox, oy));
    }
  }
}

/// Renders the contextual floating PT-BR interaction pill above the nearest
/// Dojang station, merchant stall, sanctuary shrine, or Korean reward gate.
class WorldPromptRenderer extends Component {
  WorldPromptRenderer({required this.getPrompt}) : super(priority: 9000);

  final ({String label, Vector2 position})? Function() getPrompt;
  double _time = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final prompt = getPrompt();
    if (prompt == null) return;

    final bob = sin(_time * 5.0) * 1.8;
    final painter = TextPainter(
      text: TextSpan(
        text: '[INTERAGIR] ${prompt.label}',
        style: const TextStyle(
          color: GameConstants.dobokWhite,
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final rect = Rect.fromCenter(
      center: Offset(prompt.position.x, prompt.position.y - 48.0 + bob),
      width: painter.width + 10.0,
      height: painter.height + 5.0,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3.0)),
      Paint()..color = GameConstants.uiLacquer,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3.0)),
      Paint()
        ..color = GameConstants.imperialGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    painter.paint(canvas, Offset(rect.left + 5.0, rect.top + 2.5));
  }
}
