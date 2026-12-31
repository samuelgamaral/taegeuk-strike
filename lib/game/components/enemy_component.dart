import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flutter/painting.dart'
    show FontWeight, TextDirection, TextPainter, TextSpan, TextStyle;

import '../../core/constants.dart';
import '../../simulation/enemy_ai.dart';
import 'arena_renderer.dart';

/// Y-sorted pixel-art renderer for enemies, mini-boss, 2-phase final boss,
/// clones, and the interactive Dojang training dummy with live combo/DPS readout.
class EnemyComponent extends PositionComponent {
  EnemyComponent({
    required this.enemy,
    required this.atlas,
    this.getDummyCombo,
    this.getDummyDps,
  }) : super(position: enemy.position.clone());

  static const double deathFadeDuration = 0.35;

  final EnemyInstance enemy;
  final PixelAtlas? atlas;
  final int Function()? getDummyCombo;
  final double Function()? getDummyDps;

  double _animTime = 0.0;
  double _deathTimer = 0.0;
  double _dummyHitTimer = 0.0;
  bool _dummyHitRight = false;

  bool get readyToRemove => enemy.isDead && _deathTimer >= deathFadeDuration;

  void notifyDummyHit({required bool fromRight}) {
    _dummyHitTimer = 0.16;
    _dummyHitRight = fromRight;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _animTime += dt;
    _dummyHitTimer = max(0.0, _dummyHitTimer - dt);
    if (enemy.isDead) {
      _deathTimer += dt;
    }
    position.setFrom(enemy.position);
    priority = position.y.round();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final isBoss = enemy.isBoss;
    final isClone = enemy.type == EnemyType.baekhoClone;
    final shadowWidth = isBoss ? 34.0 : (isClone ? 24.0 : 20.0);
    final shadowHeight = isBoss ? 12.0 : 8.0;
    final fade = enemy.isDead
        ? (1.0 - _deathTimer / deathFadeDuration).clamp(0.0, 1.0)
        : 1.0;

    // 1. Contact ink shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 1),
        width: shadowWidth,
        height: shadowHeight,
      ),
      Paint()..color = Color.fromRGBO(20, 24, 36, 0.42 * fade),
    );

    // 2. Assassin blink shimmer preview during telegraph.
    if (enemy.isShimmering) {
      final shimmer = 0.25 + 0.20 * sin(_animTime * 28.0);
      canvas.drawCircle(
        const Offset(0, -14),
        14.0,
        Paint()..color = GameConstants.imperialGold.withValues(alpha: shimmer),
      );
    }

    // 3. Resolve exact manifest frame using absolute x, y, w, h rects.
    final (entityKey, frameKey) = _resolveSpriteKey();
    var frame = atlas?.enemyFrame(entityKey, frameKey);
    // Handle asymmetric boss frames safely (`baekho_p1` lacks `die`; `baekho_p2` lacks `hurt`).
    if (frame == null && enemy.type == EnemyType.graoMestreBaekho) {
      frame =
          atlas?.enemyFrame('baekho_p2', frameKey) ??
          atlas?.enemyFrame('baekho_p1', frameKey) ??
          atlas?.enemyFrame('baekho_p2', 'idle');
    }

    final facingRight = enemy.facing.x >= 0.0;
    final flipX = !facingRight;
    final scale = isClone ? 0.78 : 1.0;

    Color? tint;
    var blendMode = BlendMode.srcATop;
    if (enemy.hitFlashTimer > 0.0) {
      tint = GameConstants.dobokWhite;
    } else if (enemy.status.isFrozen) {
      tint = const Color(0xFF8CE2FF);
      blendMode = BlendMode.modulate;
    } else if (enemy.status.isChilled) {
      tint = const Color(0xFFB3D9FF);
      blendMode = BlendMode.modulate;
    } else if (isClone) {
      tint = const Color(0xFF8FA0D8);
      blendMode = BlendMode.modulate;
    }

    final opacity = (isClone ? 0.78 : 1.0) * fade;
    if (frame != null) {
      frame.draw(
        canvas,
        Vector2.zero(),
        flipX: flipX,
        scale: scale,
        opacity: opacity,
        tint: tint,
        tintBlendMode: blendMode,
      );
    } else {
      _drawFallbackEnemy(canvas, scale, opacity);
    }

    // 4. Frontal shield arc indicator for Monge de Escudo.
    if (!enemy.isDead &&
        enemy.hasFrontalShield &&
        enemy.shieldBrokenTimer <= 0.0) {
      final shieldAngle = atan2(enemy.facing.y, enemy.facing.x);
      canvas.drawArc(
        Rect.fromCenter(center: const Offset(0, -13), width: 28, height: 28),
        shieldAngle - 0.72,
        1.44,
        false,
        Paint()
          ..color = GameConstants.imperialGold.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    if (enemy.isDead) return;

    // 5. Elemental & CC status overlays.
    final headY = isBoss ? -46.0 : -31.0;
    if (enemy.status.isBurning) {
      final flicker = sin(_animTime * 16.0 + enemy.id.hashCode) * 2.0;
      canvas.drawCircle(
        Offset(flicker, headY + 12.0),
        4.0,
        Paint()..color = const Color(0xCCFF6B1A),
      );
      canvas.drawCircle(
        Offset(-flicker * 0.6, headY + 10.0),
        2.5,
        Paint()..color = GameConstants.imperialGold.withValues(alpha: 0.85),
      );
    }
    if (enemy.status.isFrozen) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(0, isBoss ? -22 : -14),
          width: isBoss ? 34 : 20,
          height: isBoss ? 40 : 26,
        ),
        Paint()
          ..color = const Color(0x668CE2FF)
          ..style = PaintingStyle.fill,
      );
    }
    if (enemy.status.isStunned) {
      for (var i = 0; i < 3; i++) {
        final angle = _animTime * 6.5 + i * (2.0 * pi / 3.0);
        canvas.drawCircle(
          Offset(cos(angle) * 9.0, headY + 2.0 + sin(angle) * 3.0),
          2.0,
          Paint()..color = GameConstants.imperialGold,
        );
      }
    }
    if (enemy.status.isMarked) {
      // Glowing Taegeuk diamond marker showing +25% melee damage bonus.
      final bob = sin(_animTime * 7.0) * 1.6;
      final path = Path()
        ..moveTo(0, headY - 9 + bob)
        ..lineTo(4, headY - 5 + bob)
        ..lineTo(0, headY - 1 + bob)
        ..lineTo(-4, headY - 5 + bob)
        ..close();
      canvas.drawPath(path, Paint()..color = GameConstants.royalBlue);
      canvas.drawPath(
        path,
        Paint()
          ..color = GameConstants.dobokWhite
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }

    // 6. Regular enemy micro HP bar (boss HP is shown in top Flutter HUD).
    if (!enemy.isBoss && !enemy.isDummy && enemy.hp < enemy.maxHp) {
      final barW = 22.0;
      final ratio = (enemy.hp / max(1, enemy.maxHp)).clamp(0.0, 1.0);
      final barY = headY + 1.0;
      canvas.drawRect(
        Rect.fromLTWH(-barW * 0.5 - 1, barY - 1, barW + 2, 5),
        Paint()..color = GameConstants.inkBlack,
      );
      canvas.drawRect(
        Rect.fromLTWH(-barW * 0.5, barY, barW * ratio, 3),
        Paint()..color = GameConstants.taegeukCrimson,
      );
    }

    // 7. Live combo / DPS readout above Dojang training dummy.
    if (enemy.isDummy) {
      final combo = getDummyCombo?.call() ?? 0;
      final dps = getDummyDps?.call() ?? 0.0;
      if (combo <= 0 && dps <= 0.0) {
        final mp = YSorterPropComponent.microLabelPainter('Treino');
        final bg = Rect.fromCenter(
          center: Offset(0, headY - 6),
          width: mp.width + 6,
          height: mp.height + 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bg, const Radius.circular(2)),
          Paint()..color = GameConstants.uiLacquer.withValues(alpha: 0.7),
        );
        mp.paint(canvas, Offset(-mp.width * 0.5, bg.top + 1));
      } else {
        final label = '$combo HITS · ${dps.toStringAsFixed(0)} DPS';
        final painter = TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              color: GameConstants.imperialGold,
              fontSize: 7.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final bg = Rect.fromCenter(
          center: Offset(0, headY - 6),
          width: painter.width + 8,
          height: painter.height + 4,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bg, const Radius.circular(3)),
          Paint()..color = GameConstants.uiLacquer,
        );
        painter.paint(canvas, Offset(-painter.width * 0.5, bg.top + 2));
      }
    }
  }

  (String, String) _resolveSpriteKey() {
    final runFrame = ((_animTime * 7.0).floor().isEven) ? 'run1' : 'run2';
    switch (enemy.type) {
      case EnemyType.recrutaSombrio:
        return (
          'recruta',
          switch (enemy.aiState) {
            EnemyAIState.dead => 'die',
            EnemyAIState.telegraph => 'windup',
            EnemyAIState.attack => 'attack',
            EnemyAIState.chase =>
              enemy.velocity.length2 > 1.0 ? runFrame : 'idle',
            _ => enemy.hitFlashTimer > 0 ? 'hurt' : 'idle',
          },
        );

      case EnemyType.arqueiroEspiritual:
        return (
          'arqueiro',
          switch (enemy.aiState) {
            EnemyAIState.dead => 'die',
            EnemyAIState.telegraph => 'aim',
            EnemyAIState.attack => 'shoot',
            EnemyAIState.chase =>
              enemy.velocity.length2 > 1.0 ? runFrame : 'idle',
            _ => enemy.hitFlashTimer > 0 ? 'hurt' : 'idle',
          },
        );

      case EnemyType.mongeEscudo:
        return (
          'monge',
          switch (enemy.aiState) {
            EnemyAIState.dead => 'die',
            EnemyAIState.telegraph => 'guard',
            EnemyAIState.attack => 'attack',
            EnemyAIState.chase =>
              enemy.velocity.length2 > 1.0 ? runFrame : 'guard',
            _ => enemy.hitFlashTimer > 0 ? 'hurt' : 'guard',
          },
        );

      case EnemyType.assassinoBambu:
        return (
          'assassino',
          switch (enemy.aiState) {
            EnemyAIState.dead => 'die',
            EnemyAIState.telegraph => 'blink',
            EnemyAIState.attack => 'attack',
            EnemyAIState.chase =>
              enemy.velocity.length2 > 1.0 ? runFrame : 'idle',
            _ => enemy.hitFlashTimer > 0 ? 'hurt' : 'idle',
          },
        );

      case EnemyType.bonecoTreino:
        if (_dummyHitTimer > 0.0) {
          return ('dummy', _dummyHitRight ? 'hit_right' : 'hit_left');
        }
        return ('dummy', 'idle');

      case EnemyType.guardaRealLanca:
        final attackFrame = enemy.activePattern == EnemyAttackPattern.coneSweep
            ? 'sweep'
            : 'charge';
        return (
          'guarda_real',
          switch (enemy.aiState) {
            EnemyAIState.dead => 'die',
            EnemyAIState.telegraph => 'windup',
            EnemyAIState.attack => attackFrame,
            EnemyAIState.chase =>
              enemy.velocity.length2 > 1.0 ? runFrame : 'idle',
            _ => enemy.hitFlashTimer > 0 ? 'hurt' : 'idle',
          },
        );

      case EnemyType.graoMestreBaekho:
        final phaseKey = enemy.bossPhase >= 2 ? 'baekho_p2' : 'baekho_p1';
        if (enemy.isDead) return ('baekho_p2', 'die');
        if (enemy.hitFlashTimer > 0.0 && enemy.bossPhase < 2) {
          return ('baekho_p1', 'hurt');
        }
        final attackFrame = switch (enemy.activePattern) {
          EnemyAttackPattern.martialDash => 'dash_kick',
          EnemyAttackPattern.axeShockwave => 'slam',
          EnemyAttackPattern.crossWave =>
            enemy.bossPhase >= 2 ? 'cross_wave' : 'wave',
          EnemyAttackPattern.crescentKick =>
            enemy.bossPhase >= 2 ? 'cross_wave' : 'wave',
          _ => 'dash_kick',
        };
        return (
          phaseKey,
          switch (enemy.aiState) {
            EnemyAIState.telegraph => 'windup',
            EnemyAIState.attack => attackFrame,
            EnemyAIState.chase =>
              enemy.velocity.length2 > 1.0 ? runFrame : 'idle',
            _ => 'idle',
          },
        );

      case EnemyType.baekhoClone:
        return (
          'baekho_p2',
          switch (enemy.aiState) {
            EnemyAIState.dead => 'die',
            EnemyAIState.telegraph => 'windup',
            EnemyAIState.attack => 'dash_kick',
            EnemyAIState.chase =>
              enemy.velocity.length2 > 1.0 ? runFrame : 'idle',
            _ => 'idle',
          },
        );
    }
  }

  void _drawFallbackEnemy(Canvas canvas, double scale, double opacity) {
    final s = 14.0 * scale;
    final color = enemy.isBoss
        ? GameConstants.taegeukCrimson
        : (enemy.isDummy ? const Color(0xFFB38652) : GameConstants.inkBlack);
    canvas.drawRect(
      Rect.fromLTWH(-s * 0.5, -s * 1.6, s, s * 1.6),
      Paint()..color = color.withValues(alpha: opacity),
    );
  }
}

/// Renders unmistakable ground warning telegraphs beneath Y-sorted characters
/// for every attacking enemy and boss.
class TelegraphRenderer extends Component {
  TelegraphRenderer({required this.getEnemies}) : super(priority: -500);

  final List<EnemyInstance> Function() getEnemies;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    for (final enemy in getEnemies()) {
      final tg = enemy.activeTelegraph;
      if (enemy.isDead || tg == null) continue;

      final p = tg.progress.clamp(0.0, 1.0);
      final baseColor = tg.color;
      switch (tg.shape) {
        case TelegraphShape.flash:
          final outerR = tg.radius;
          final innerR = outerR * p;
          canvas.drawCircle(
            Offset(tg.origin.x, tg.origin.y),
            innerR,
            Paint()..color = baseColor.withValues(alpha: 0.22 + 0.18 * p),
          );
          canvas.drawCircle(
            Offset(tg.origin.x, tg.origin.y),
            outerR,
            Paint()
              ..color = baseColor.withValues(alpha: 0.65)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4,
          );

        case TelegraphShape.laserLine:
          final strokeW = max(2.0, tg.radius * 0.9);
          canvas.drawLine(
            Offset(tg.origin.x, tg.origin.y),
            Offset(tg.target.x, tg.target.y),
            Paint()
              ..color = baseColor.withValues(alpha: 0.22 + 0.25 * p)
              ..strokeWidth = strokeW * (0.4 + 0.6 * p)
              ..strokeCap = StrokeCap.round,
          );
          canvas.drawLine(
            Offset(tg.origin.x, tg.origin.y),
            Offset(tg.target.x, tg.target.y),
            Paint()
              ..color = GameConstants.dobokWhite.withValues(
                alpha: 0.45 + 0.45 * p,
              )
              ..strokeWidth = 1.2,
          );

        case TelegraphShape.circleAoe:
          final r = tg.radius;
          canvas.drawCircle(
            Offset(tg.origin.x, tg.origin.y),
            r,
            Paint()..color = baseColor.withValues(alpha: 0.16),
          );
          canvas.drawCircle(
            Offset(tg.origin.x, tg.origin.y),
            r * p,
            Paint()..color = baseColor.withValues(alpha: 0.34),
          );
          canvas.drawCircle(
            Offset(tg.origin.x, tg.origin.y),
            r,
            Paint()
              ..color = baseColor.withValues(alpha: 0.85)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.8,
          );

        case TelegraphShape.coneSweep:
          final dir = tg.target - tg.origin;
          final baseAngle = atan2(dir.y, dir.x);
          final arc = tg.arcRadians > 0 ? tg.arcRadians : pi * 0.8;
          final rect = Rect.fromCenter(
            center: Offset(tg.origin.x, tg.origin.y),
            width: tg.radius * 2.0,
            height: tg.radius * 2.0,
          );
          final innerRect = Rect.fromCenter(
            center: Offset(tg.origin.x, tg.origin.y),
            width: tg.radius * 2.0 * p,
            height: tg.radius * 2.0 * p,
          );
          canvas.drawArc(
            rect,
            baseAngle - arc * 0.5,
            arc,
            true,
            Paint()..color = baseColor.withValues(alpha: 0.16),
          );
          canvas.drawArc(
            innerRect,
            baseAngle - arc * 0.5,
            arc,
            true,
            Paint()..color = baseColor.withValues(alpha: 0.38),
          );
          canvas.drawArc(
            rect,
            baseAngle - arc * 0.5,
            arc,
            true,
            Paint()
              ..color = baseColor.withValues(alpha: 0.82)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4,
          );

        case TelegraphShape.crossWave:
          const armColors = [
            GameConstants.imperialGold,
            GameConstants.taegeukCrimson,
            GameConstants.royalBlue,
            GameConstants.dancheongJade,
          ];
          for (var i = 0; i < 4; i++) {
            final angle = i * pi * 0.5;
            final end = Offset(
              tg.origin.x + cos(angle) * tg.radius,
              tg.origin.y + sin(angle) * tg.radius,
            );
            canvas.drawLine(
              Offset(tg.origin.x, tg.origin.y),
              end,
              Paint()
                ..color = armColors[i].withValues(alpha: 0.32 + 0.45 * p)
                ..strokeWidth = 8.0 * (0.4 + 0.6 * p)
                ..strokeCap = StrokeCap.round,
            );
          }
      }
    }
  }
}
