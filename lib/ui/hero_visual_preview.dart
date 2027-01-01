import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../game/components/arena_renderer.dart';
import '../game/components/hero_visual_composer.dart';
import '../models/belt_and_meta.dart';
import '../models/hero_build.dart';

/// Live animated pixel-art hero preview used inside the Constellation node
/// inspector and the *Aparência & Classes* drawer.
class HeroVisualPreview extends StatefulWidget {
  const HeroVisualPreview({
    super.key,
    required this.loadout,
    required this.beltRank,
    this.scale = 3.5,
    this.poseKey = 'idle',
    this.atlas,
    this.backgroundColor = const Color(0x55141824),
  });

  final HeroLoadout loadout;
  final BeltRank beltRank;
  final double scale;
  final String poseKey;
  final PixelAtlas? atlas;
  final Color backgroundColor;

  @override
  State<HeroVisualPreview> createState() => _HeroVisualPreviewState();
}

class _HeroVisualPreviewState extends State<HeroVisualPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: GameConstants.imperialGold.withValues(alpha: 0.35),
        ),
      ),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final animTime = _controller.value * 4.0;
          final effectivePose =
              widget.poseKey == 'idle' && ((animTime * 2.2).floor().isOdd)
              ? 'idle2'
              : widget.poseKey;
          return ClipRect(
            child: CustomPaint(
              painter: _HeroPreviewPainter(
                loadout: widget.loadout,
                beltRank: widget.beltRank,
                scale: widget.scale,
                poseKey: effectivePose,
                atlas: widget.atlas,
                animTime: animTime,
              ),
              child: const SizedBox.expand(),
            ),
          );
        },
      ),
    );
  }
}

class _HeroPreviewPainter extends CustomPainter {
  const _HeroPreviewPainter({
    required this.loadout,
    required this.beltRank,
    required this.scale,
    required this.poseKey,
    required this.atlas,
    required this.animTime,
  });

  final HeroLoadout loadout;
  final BeltRank beltRank;
  final double scale;
  final String poseKey;
  final PixelAtlas? atlas;
  final double animTime;

  @override
  void paint(Canvas canvas, Size size) {
    final footX = size.width * 0.5;
    final footY = size.height * 0.84;
    final effectiveScale = scale.clamp(1.0, (size.height / 36.0).clamp(1.0, 5.0));

    canvas.save();
    canvas.translate(footX, footY);
    canvas.scale(effectiveScale, effectiveScale);

    // Subtle ground ink shadow matching arena FighterComponent.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 1), width: 20, height: 7),
      Paint()..color = const Color(0x66141824),
    );

    HeroVisualComposer.paintHero(
      canvas: canvas,
      poseKey: poseKey,
      loadout: loadout,
      beltRank: beltRank,
      atlas: atlas,
      animTime: animTime,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HeroPreviewPainter oldDelegate) {
    return oldDelegate.animTime != animTime ||
        oldDelegate.poseKey != poseKey ||
        oldDelegate.beltRank != beltRank ||
        oldDelegate.loadout.activeClassId != loadout.activeClassId ||
        oldDelegate.loadout.weaponId != loadout.weaponId ||
        oldDelegate.loadout.armorId != loadout.armorId ||
        oldDelegate.loadout.headgearId != loadout.headgearId ||
        oldDelegate.loadout.backId != loadout.backId ||
        oldDelegate.loadout.auraId != loadout.auraId ||
        oldDelegate.scale != scale ||
        oldDelegate.atlas != atlas;
  }
}
