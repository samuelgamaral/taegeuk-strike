import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../models/boon.dart';

/// Payload displayed in [BoonCelebrationBanner] after picking or upgrading a
/// Boon during a run.
class BoonCelebrationData {
  const BoonCelebrationData({
    this.boonId,
    this.isGold = false,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    this.rarity,
    this.level = 1,
  });

  final BoonId? boonId;
  final bool isGold;
  final String title;
  final String subtitle;
  final Color accentColor;
  final BoonRarity? rarity;
  final int level;
}

/// Multi-layer vector emblem painting distinct animated artwork for all 16
/// Trigram [BoonId]s plus the *Yeopjeon* gold coin fallback.
class BoonArtwork extends StatelessWidget {
  const BoonArtwork({
    super.key,
    this.boonId,
    this.isGold = false,
    this.rarity = BoonRarity.common,
    this.phase = 0.0,
    this.size = 56.0,
    this.compact = false,
  });

  final BoonId? boonId;
  final bool isGold;
  final BoonRarity rarity;
  final double phase;
  final double size;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BoonArtworkPainter(
          boonId: boonId,
          isGold: isGold,
          rarity: rarity,
          phase: phase,
          compact: compact,
        ),
      ),
    );
  }
}

class _BoonArtworkPainter extends CustomPainter {
  const _BoonArtworkPainter({
    required this.boonId,
    required this.isGold,
    required this.rarity,
    required this.phase,
    required this.compact,
  });

  final BoonId? boonId;
  final bool isGold;
  final BoonRarity rarity;
  final double phase;
  final bool compact;

  Color _primaryColor() {
    if (isGold || boonId == null) return GameConstants.imperialGold;
    return switch (BoonCatalog.byId(boonId!).trigram) {
      Trigram.geon => const Color(0xFF4BA6FF),
      Trigram.ri => GameConstants.taegeukCrimson,
      Trigram.gam => const Color(0xFF4DE0FF),
      Trigram.gon => GameConstants.dancheongJade,
    };
  }

  Color _secondaryColor() {
    if (isGold || boonId == null) return const Color(0xFFFFF3B0);
    return switch (BoonCatalog.byId(boonId!).trigram) {
      Trigram.geon => GameConstants.imperialGold,
      Trigram.ri => const Color(0xFFFF9A3C),
      Trigram.gam => const Color(0xFFE6FAFF),
      Trigram.gon => GameConstants.imperialGold,
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = Offset(size.width * 0.5, size.height * 0.5);
    final primary = _primaryColor();
    final secondary = _secondaryColor();
    final t = phase * 2 * pi;
    final pulse = 0.5 + 0.5 * sin(t);
    final rimColor = isGold
        ? GameConstants.imperialGold
        : (rarity == BoonRarity.rare
              ? const Color(0xFF4C96FF)
              : rarity.color);

    // Background medallion plate.
    final radius = s * (compact ? 0.48 : 0.47);
    final bgShader = RadialGradient(
      colors: [
        Color.lerp(primary, const Color(0xFF101522), 0.35)!,
        const Color(0xFF0A0D16),
      ],
      stops: const [0.0, 1.0],
    ).createShader(Rect.fromCircle(center: c, radius: radius));

    canvas.drawCircle(c, radius, Paint()..shader = bgShader);

    if (!compact) {
      // Soft halo bloom.
      canvas.drawCircle(
        c,
        radius * (0.80 + 0.08 * pulse),
        Paint()..color = primary.withValues(alpha: 0.16 + 0.10 * pulse),
      );
      // Outer ornate rotating ticks.
      final tickCount = rarity == BoonRarity.epic ? 8 : 4;
      final tickPaint = Paint()
        ..color = rimColor.withValues(alpha: 0.72)
        ..strokeWidth = s * 0.028
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < tickCount; i++) {
        final a = t * 0.25 + i * (2 * pi / tickCount);
        final r0 = radius * 0.87;
        final r1 = radius * 0.99;
        canvas.drawLine(
          c + Offset(cos(a) * r0, sin(a) * r0),
          c + Offset(cos(a) * r1, sin(a) * r1),
          tickPaint,
        );
      }
    }

    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..color = rimColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? max(1.1, s * 0.075) : max(1.6, s * 0.045),
    );

    // Transform into normalized [-1..1] space for ultra-clean vector emblems.
    canvas.save();
    canvas.translate(c.dx, c.dy);
    final glyphScale = radius * (compact ? 0.80 : 0.74);
    canvas.scale(glyphScale, glyphScale);

    if (isGold || boonId == null) {
      _drawYeopjeonCoins(canvas, primary, secondary, t, pulse);
    } else {
      switch (boonId!) {
        // ☰ Geon
        case BoonId.chuteRelampago:
          _drawChuteRelampago(canvas, primary, secondary, t, pulse);
        case BoonId.passoDoTrovao:
          _drawPassoDoTrovao(canvas, primary, secondary, t, pulse);
        case BoonId.kihapTempestuoso:
          _drawKihapTempestuoso(canvas, primary, secondary, t, pulse);
        case BoonId.ventoCeleste:
          _drawVentoCeleste(canvas, primary, secondary, t, pulse);
        // ☲ Ri
        case BoonId.chamaDoDragao:
          _drawChamaDoDragao(canvas, primary, secondary, t, pulse);
        case BoonId.rastroIncandescente:
          _drawRastroIncandescente(canvas, primary, secondary, t, pulse);
        case BoonId.tornadoSolar:
          _drawTornadoSolar(canvas, primary, secondary, t, pulse);
        case BoonId.espiritoArdente:
          _drawEspiritoArdente(canvas, primary, secondary, t, pulse);
        // ☵ Gam
        case BoonId.mareGelida:
          _drawMareGelida(canvas, primary, secondary, t, pulse);
        case BoonId.fluxoSereno:
          _drawFluxoSereno(canvas, primary, secondary, t, pulse);
        case BoonId.ondaDeLotus:
          _drawOndaDeLotus(canvas, primary, secondary, t, pulse);
        case BoonId.fonteDaMontanha:
          _drawFonteDaMontanha(canvas, primary, secondary, t, pulse);
        // ☷ Gon
        case BoonId.forcaDaRocha:
          _drawForcaDaRocha(canvas, primary, secondary, t, pulse);
        case BoonId.muralhaDeJade:
          _drawMuralhaDeJade(canvas, primary, secondary, t, pulse);
        case BoonId.terremotoNaeryo:
          _drawTerremotoNaeryo(canvas, primary, secondary, t, pulse);
        case BoonId.posturaInabalavel:
          _drawPosturaInabalavel(canvas, primary, secondary, t, pulse);
      }
    }

    canvas.restore();
  }

  void _drawYeopjeonCoins(
    Canvas canvas,
    Color gold,
    Color shine,
    double t,
    double pulse,
  ) {
    final back = const Offset(-0.24, -0.18);
    final front = Offset(0.18, 0.16 + sin(t) * 0.04);
    for (final pos in [back, front]) {
      canvas.drawCircle(pos, 0.48, Paint()..color = const Color(0xFF9C6D00));
      canvas.drawCircle(pos, 0.42, Paint()..color = gold);
      canvas.drawCircle(
        pos,
        0.42,
        Paint()
          ..color = shine
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.07,
      );
      canvas.drawRect(
        Rect.fromCenter(center: pos, width: 0.24, height: 0.24),
        Paint()..color = const Color(0xFF141824),
      );
    }
    _drawStar(
      canvas,
      Offset(-0.42, -0.52),
      0.16 + 0.06 * pulse,
      shine,
    );
  }

  void _drawChuteRelampago(
    Canvas canvas,
    Color blue,
    Color gold,
    double t,
    double pulse,
  ) {
    // Dynamic arc kick silhouette.
    final leg = Path()
      ..moveTo(-0.68, 0.50)
      ..lineTo(-0.18, 0.12)
      ..lineTo(0.45, -0.22)
      ..lineTo(0.62, -0.10)
      ..lineTo(-0.08, 0.34)
      ..close();
    canvas.drawPath(leg, Paint()..color = GameConstants.dobokWhite);
    // Forked lightning bolt cutting across.
    final bolt = Path()
      ..moveTo(-0.10, -0.78)
      ..lineTo(-0.34, -0.06)
      ..lineTo(0.08, -0.04)
      ..lineTo(-0.18, 0.72)
      ..lineTo(0.38, -0.18)
      ..lineTo(-0.02, -0.20)
      ..lineTo(0.24, -0.78)
      ..close();
    canvas.drawPath(bolt, Paint()..color = blue.withValues(alpha: 0.65));
    canvas.drawPath(bolt, Paint()..color = gold);
    _drawStar(canvas, Offset(0.50, -0.35), 0.18 + 0.05 * pulse, Colors.white);
  }

  void _drawPassoDoTrovao(
    Canvas canvas,
    Color blue,
    Color gold,
    double t,
    double pulse,
  ) {
    // Three speed chevrons.
    for (var i = 0; i < 3; i++) {
      final ox = -0.55 + i * 0.25 + sin(t) * 0.04;
      final chev = Path()
        ..moveTo(ox, -0.45)
        ..lineTo(ox + 0.30, 0)
        ..lineTo(ox, 0.45);
      canvas.drawPath(
        chev,
        Paint()
          ..color = (i == 2 ? gold : blue).withValues(alpha: 0.35 + i * 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.13
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    final spark = Path()
      ..moveTo(0.26, -0.68)
      ..lineTo(0.02, -0.10)
      ..lineTo(0.36, -0.06)
      ..lineTo(0.06, 0.66);
    canvas.drawPath(
      spark,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.75 + 0.25 * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.10
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawKihapTempestuoso(
    Canvas canvas,
    Color blue,
    Color gold,
    double t,
    double pulse,
  ) {
    // Crackling outer ring arcs.
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 0.68),
        t * 0.8 + i * (2 * pi / 3),
        1.25,
        false,
        Paint()
          ..color = i.isEven ? gold : blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.11
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(
      Offset.zero,
      0.40 + 0.05 * pulse,
      Paint()..color = blue,
    );
    canvas.drawCircle(
      Offset.zero,
      0.24,
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
  }

  void _drawVentoCeleste(
    Canvas canvas,
    Color blue,
    Color gold,
    double t,
    double pulse,
  ) {
    // Swirling gale ribbons.
    final swirl = Path()
      ..moveTo(-0.72, 0.24)
      ..cubicTo(-0.25, -0.58, 0.45, -0.58, 0.66, -0.12)
      ..cubicTo(0.76, 0.10, 0.40, 0.30, 0.16, 0.14);
    canvas.drawPath(
      swirl,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.14
        ..strokeCap = StrokeCap.round,
    );
    final swirl2 = Path()
      ..moveTo(-0.56, 0.50)
      ..cubicTo(-0.08, 0.16, 0.46, 0.58, 0.72, 0.20);
    canvas.drawPath(
      swirl2,
      Paint()
        ..color = blue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.11
        ..strokeCap = StrokeCap.round,
    );
    // Stylized Gureum cloud crown.
    final dy = sin(t) * 0.04;
    canvas.drawCircle(Offset(-0.22, -0.22 + dy), 0.22, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(0.06, -0.30 + dy), 0.25, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(0.30, -0.20 + dy), 0.19, Paint()..color = Colors.white);
  }

  void _drawChamaDoDragao(
    Canvas canvas,
    Color crimson,
    Color orange,
    double t,
    double pulse,
  ) {
    final sway = sin(t) * 0.07;
    final outer = Path()
      ..moveTo(0, 0.78)
      ..cubicTo(-0.68, 0.52, -0.62, -0.18, -0.12 + sway, -0.78)
      ..cubicTo(0.14, -0.30, 0.38, -0.52, 0.48 + sway, -0.18)
      ..cubicTo(0.68, 0.32, 0.44, 0.68, 0, 0.78)
      ..close();
    canvas.drawPath(outer, Paint()..color = crimson);

    final inner = Path()
      ..moveTo(0, 0.64)
      ..cubicTo(-0.36, 0.42, -0.30, -0.02, -0.04 + sway * 0.6, -0.44)
      ..cubicTo(0.24, -0.10, 0.32, 0.32, 0, 0.64)
      ..close();
    canvas.drawPath(inner, Paint()..color = orange);

    canvas.drawCircle(
      Offset(0, 0.26),
      0.16 + 0.04 * pulse,
      Paint()..color = const Color(0xFFFFF2B2),
    );
  }

  void _drawRastroIncandescente(
    Canvas canvas,
    Color crimson,
    Color orange,
    double t,
    double pulse,
  ) {
    for (var i = 0; i < 3; i++) {
      final offset = -0.44 + i * 0.34;
      final trail = Path()
        ..moveTo(offset - 0.16, 0.58 - i * 0.12)
        ..quadraticBezierTo(
          offset + 0.06,
          -0.06,
          offset - 0.04,
          -0.56 + i * 0.08,
        )
        ..quadraticBezierTo(
          offset + 0.26,
          0.02,
          offset + 0.14,
          0.54 - i * 0.12,
        )
        ..close();
      canvas.drawPath(trail, Paint()..color = i.isEven ? crimson : orange);
    }
    _drawStar(canvas, Offset(0.42, -0.40 + sin(t) * 0.08), 0.16, const Color(0xFFFFF2B2));
  }

  void _drawTornadoSolar(
    Canvas canvas,
    Color crimson,
    Color orange,
    double t,
    double pulse,
  ) {
    canvas.save();
    canvas.rotate(t * 0.6);
    for (var i = 0; i < 4; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 0.72),
        i * pi * 0.5,
        0.95,
        false,
        Paint()
          ..color = i.isEven ? crimson : orange
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.14
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
    canvas.drawCircle(
      Offset.zero,
      0.34 + 0.05 * pulse,
      Paint()..color = orange,
    );
    canvas.drawCircle(
      Offset.zero,
      0.18,
      Paint()..color = const Color(0xFFFFF6C7),
    );
  }

  void _drawEspiritoArdente(
    Canvas canvas,
    Color crimson,
    Color orange,
    double t,
    double pulse,
  ) {
    final flap = sin(t) * 0.08;
    final leftWing = Path()
      ..moveTo(-0.08, 0.22)
      ..quadraticBezierTo(-0.78, 0.08, -0.72, -0.48 + flap)
      ..quadraticBezierTo(-0.36, -0.34, -0.06, -0.08)
      ..close();
    final rightWing = Path()
      ..moveTo(0.08, 0.22)
      ..quadraticBezierTo(0.78, 0.08, 0.72, -0.48 + flap)
      ..quadraticBezierTo(0.36, -0.34, 0.06, -0.08)
      ..close();
    canvas.drawPath(leftWing, Paint()..color = crimson);
    canvas.drawPath(rightWing, Paint()..color = crimson);
    final tail = Path()
      ..moveTo(0, -0.56)
      ..lineTo(-0.20, 0.16)
      ..lineTo(0, 0.72)
      ..lineTo(0.20, 0.16)
      ..close();
    canvas.drawPath(tail, Paint()..color = orange);
    _drawStar(canvas, Offset(0, -0.14), 0.20 + 0.04 * pulse, const Color(0xFFFFF6C7));
  }

  void _drawMareGelida(
    Canvas canvas,
    Color cyan,
    Color white,
    double t,
    double pulse,
  ) {
    final wave = Path()
      ..moveTo(-0.76, 0.42)
      ..cubicTo(-0.46, -0.30, 0.10, -0.48, 0.56, -0.10)
      ..cubicTo(0.28, -0.02, 0.14, 0.20, 0.74, 0.42)
      ..close();
    canvas.drawPath(wave, Paint()..color = cyan);
    // Faceted ice shards.
    for (final x in [-0.36, 0.0, 0.34]) {
      final shard = Path()
        ..moveTo(x, -0.68 + x.abs() * 0.4)
        ..lineTo(x + 0.13, -0.10)
        ..lineTo(x, 0.12)
        ..lineTo(x - 0.13, -0.10)
        ..close();
      canvas.drawPath(shard, Paint()..color = white.withValues(alpha: 0.92));
    }
  }

  void _drawFluxoSereno(
    Canvas canvas,
    Color cyan,
    Color white,
    double t,
    double pulse,
  ) {
    // Ripples.
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 0.46),
        width: 1.24 + 0.12 * pulse,
        height: 0.32,
      ),
      Paint()
        ..color = cyan.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.09,
    );
    // Teardrop.
    final drop = Path()
      ..moveTo(0, -0.68 + sin(t) * 0.04)
      ..cubicTo(0.46, -0.06, 0.44, 0.38, 0, 0.44)
      ..cubicTo(-0.44, 0.38, -0.46, -0.06, 0, -0.68 + sin(t) * 0.04)
      ..close();
    canvas.drawPath(drop, Paint()..color = cyan);
    canvas.drawCircle(const Offset(-0.14, 0.06), 0.11, Paint()..color = white);
  }

  void _drawOndaDeLotus(
    Canvas canvas,
    Color cyan,
    Color white,
    double t,
    double pulse,
  ) {
    for (var i = -2; i <= 2; i++) {
      canvas.save();
      canvas.translate(0, 0.36);
      canvas.rotate(i * 0.42);
      final petal = Path()
        ..moveTo(0, 0)
        ..cubicTo(-0.24, -0.34, -0.18, -0.78, 0, -0.96)
        ..cubicTo(0.18, -0.78, 0.24, -0.34, 0, 0)
        ..close();
      canvas.drawPath(
        petal,
        Paint()..color = i.isEven ? white : cyan,
      );
      canvas.restore();
    }
    canvas.drawCircle(
      const Offset(0, 0.18),
      0.16 + 0.04 * pulse,
      Paint()..color = GameConstants.imperialGold,
    );
  }

  void _drawFonteDaMontanha(
    Canvas canvas,
    Color cyan,
    Color white,
    double t,
    double pulse,
  ) {
    final peak = Path()
      ..moveTo(-0.78, 0.62)
      ..lineTo(-0.10, -0.62)
      ..lineTo(0.76, 0.62)
      ..close();
    canvas.drawPath(peak, Paint()..color = const Color(0xFF476C8A));
    final snowCap = Path()
      ..moveTo(-0.10, -0.62)
      ..lineTo(-0.34, -0.16)
      ..lineTo(-0.10, -0.24)
      ..lineTo(0.16, -0.14)
      ..close();
    canvas.drawPath(snowCap, Paint()..color = white);
    // Cascading water ribbon.
    canvas.drawRect(
      const Rect.fromLTWH(-0.12, -0.10, 0.20, 0.72),
      Paint()..color = cyan,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 0.62), width: 0.72 + 0.08 * pulse, height: 0.18),
      Paint()..color = white.withValues(alpha: 0.78),
    );
  }

  void _drawForcaDaRocha(
    Canvas canvas,
    Color jade,
    Color gold,
    double t,
    double pulse,
  ) {
    final rock = Path()
      ..moveTo(-0.56, -0.28)
      ..lineTo(-0.16, -0.66)
      ..lineTo(0.42, -0.52)
      ..lineTo(0.68, 0.06)
      ..lineTo(0.32, 0.66)
      ..lineTo(-0.42, 0.60)
      ..lineTo(-0.70, 0.12)
      ..close();
    canvas.drawPath(rock, Paint()..color = const Color(0xFF6B655D));
    canvas.drawPath(
      rock,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.08,
    );
    // Glowing jade fracture lines.
    final crack = Path()
      ..moveTo(-0.10, -0.52)
      ..lineTo(0.08, -0.06)
      ..lineTo(-0.24, 0.18)
      ..lineTo(0.18, 0.56);
    canvas.drawPath(
      crack,
      Paint()
        ..color = jade.withValues(alpha: 0.8 + 0.2 * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.10
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawMuralhaDeJade(
    Canvas canvas,
    Color jade,
    Color gold,
    double t,
    double pulse,
  ) {
    final hex = Path();
    for (var i = 0; i < 6; i++) {
      final a = -pi * 0.5 + i * (pi / 3);
      final p = Offset(cos(a) * 0.70, sin(a) * 0.76);
      if (i == 0) {
        hex.moveTo(p.dx, p.dy);
      } else {
        hex.lineTo(p.dx, p.dy);
      }
    }
    hex.close();
    canvas.drawPath(hex, Paint()..color = jade);
    canvas.drawPath(
      hex,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.10,
    );
    final inner = Path();
    for (var i = 0; i < 6; i++) {
      final a = -pi * 0.5 + i * (pi / 3);
      final p = Offset(cos(a) * 0.40, sin(a) * 0.44);
      if (i == 0) {
        inner.moveTo(p.dx, p.dy);
      } else {
        inner.lineTo(p.dx, p.dy);
      }
    }
    inner.close();
    canvas.drawPath(
      inner,
      Paint()..color = const Color(0xFF6EF5CA).withValues(alpha: 0.55 + 0.25 * pulse),
    );
  }

  void _drawTerremotoNaeryo(
    Canvas canvas,
    Color jade,
    Color gold,
    double t,
    double pulse,
  ) {
    // Seismic ground rings.
    for (var i = 0; i < 2; i++) {
      final r = 0.34 + i * 0.22 + 0.06 * pulse;
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 0.46), width: r * 2.1, height: r * 0.56),
        Paint()
          ..color = i == 0 ? gold : jade
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.09,
      );
    }
    // Descending golden axe-kick wedge.
    final wedge = Path()
      ..moveTo(-0.22, -0.78)
      ..lineTo(0.22, -0.78)
      ..lineTo(0.08, 0.38)
      ..lineTo(-0.08, 0.38)
      ..close();
    canvas.drawPath(wedge, Paint()..color = gold);
  }

  void _drawPosturaInabalavel(
    Canvas canvas,
    Color jade,
    Color gold,
    double t,
    double pulse,
  ) {
    // Outer stalwart ring.
    canvas.drawCircle(
      Offset.zero,
      0.70,
      Paint()
        ..color = gold.withValues(alpha: 0.72 + 0.20 * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.10,
    );
    // Split Taegeuk center core.
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 0.44),
      pi,
      pi,
      true,
      Paint()..color = GameConstants.taegeukCrimson,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 0.44),
      0,
      pi,
      true,
      Paint()..color = const Color(0xFF2D82E0),
    );
    canvas.drawCircle(const Offset(-0.22, 0), 0.22, Paint()..color = GameConstants.taegeukCrimson);
    canvas.drawCircle(const Offset(0.22, 0), 0.22, Paint()..color = const Color(0xFF2D82E0));
    // Grounding jade base bar.
    canvas.drawRect(
      const Rect.fromLTWH(-0.62, 0.56, 1.24, 0.14),
      Paint()..color = jade,
    );
  }

  void _drawStar(Canvas canvas, Offset center, double r, Color color) {
    final p = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.28, center.dy - r * 0.28)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx + r * 0.28, center.dy + r * 0.28)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.28, center.dy + r * 0.28)
      ..lineTo(center.dx - r, center.dy)
      ..lineTo(center.dx - r * 0.28, center.dy - r * 0.28)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _BoonArtworkPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.boonId != boonId ||
        oldDelegate.isGold != isGold ||
        oldDelegate.rarity != rarity ||
        oldDelegate.compact != compact;
  }
}
