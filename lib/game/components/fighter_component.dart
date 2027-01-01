import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/constants.dart';
import '../../models/belt_and_meta.dart';
import '../../models/hero_build.dart';
import '../../simulation/movement_controller.dart';
import 'arena_renderer.dart';
import 'hero_visual_composer.dart';

/// Y-sorted pixel-art renderer for the Taekwondo fighter, composing all 9
/// visual layers (aura, back, base, armor, belt, headgear, weapon, front aura,
/// hit-flash) via [HeroVisualComposer].
class FighterComponent extends PositionComponent {
  FighterComponent({
    required this.controller,
    required this.atlas,
    required this.getBeltRank,
    required this.getShield,
    this.getLoadout,
  });

  final MovementController controller;
  final PixelAtlas? atlas;
  final BeltRank Function() getBeltRank;
  final int Function() getShield;
  final HeroLoadout Function()? getLoadout;

  double _animTime = 0.0;
  double _hitFlashTimer = 0.0;

  void triggerHitFlash([double duration = 0.12]) {
    _hitFlashTimer = max(_hitFlashTimer, duration);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _animTime += dt;
    _hitFlashTimer = max(0.0, _hitFlashTimer - dt);
    position.setFrom(controller.position);
    priority = position.y.round();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final beltRank = getBeltRank();
    final shield = getShield();
    final loadout = getLoadout?.call() ?? HeroLoadout.initial();
    final facingLeft = controller.facing.x < -0.05;

    // 1. Dash afterimages drawn in local coordinates relative to current pos.
    final dashFrame = atlas?.heroFrame('dash');
    for (final ghost in controller.ghosts) {
      final t = (1.0 - ghost.age / MovementController.dashGhostLifetime).clamp(
        0.0,
        1.0,
      );
      final ghostTint = HeroVisualComposer.dashGhostTintFor(
        loadout,
        ghost.golden ? BeltRank.black : beltRank,
        ghost.facing.x >= 0,
      );
      final localPos = ghost.position - position;
      if (dashFrame != null) {
        dashFrame.draw(
          canvas,
          localPos,
          flipX: ghost.facing.x < -0.05,
          opacity: t * 0.55,
          tint: ghostTint,
          tintBlendMode: BlendMode.srcATop,
        );
      } else {
        canvas.drawCircle(
          Offset(localPos.x, localPos.y - 12),
          9.0,
          Paint()..color = ghostTint.withValues(alpha: t * 0.45),
        );
      }
    }

    // 2. Ground elliptical ink shadow.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 1), width: 20, height: 8),
      Paint()..color = const Color(0x66141824),
    );

    // 3. Perfect Dodge counter-ready golden ring or Jade Shield aura.
    if (controller.isPerfectDodgeCounterReady) {
      final pulse = 0.6 + 0.35 * sin(_animTime * 18.0);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 0), width: 28, height: 14),
        Paint()
          ..color = GameConstants.imperialGold.withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
    if (shield > 0) {
      final pulse = 0.30 + 0.14 * sin(_animTime * 6.0);
      canvas.drawCircle(
        const Offset(0, -13),
        16.0,
        Paint()
          ..color = GameConstants.dancheongJade.withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // 4. Composite all 9 pixel-aligned hero layers.
    final frameKey = _selectFrameKey();
    final invulnBlink =
        controller.isInvulnerable &&
        controller.action != FighterAction.dash &&
        controller.action != FighterAction.fury &&
        ((_animTime * 24).floor().isEven);
    final opacity = invulnBlink ? 0.52 : 1.0;

    HeroVisualComposer.paintHero(
      canvas: canvas,
      poseKey: frameKey,
      loadout: loadout,
      beltRank: beltRank,
      atlas: atlas,
      flipX: facingLeft,
      opacity: opacity,
      hitFlash: _hitFlashTimer > 0.0,
      animTime: _animTime,
    );
  }

  String _selectFrameKey() {
    switch (controller.action) {
      case FighterAction.idle:
        return ((_animTime * 2.8).floor().isEven) ? 'idle' : 'idle2';
      case FighterAction.move:
        final step = (_animTime * 11.0).floor() % 4;
        return 'run${step + 1}';
      case FighterAction.dash:
        return 'dash';
      case FighterAction.hurt:
        return 'hurt';
      case FighterAction.kick1:
        return 'kick1';
      case FighterAction.kick2:
        return 'kick2';
      case FighterAction.kick3:
        return 'kick3';
      case FighterAction.dashKick:
        return 'dash_kick';
      case FighterAction.special:
        return ((controller.actionTimer * 18.0).floor().isEven)
            ? 'special'
            : 'special2';
      case FighterAction.kiCast:
        return 'ki';
      case FighterAction.fury:
        return 'fury';
    }
  }
}
