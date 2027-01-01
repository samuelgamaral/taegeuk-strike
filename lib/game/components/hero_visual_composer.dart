import 'dart:math';
import 'dart:ui';

import 'package:flame/extensions.dart';

import '../../core/constants.dart';
import '../../models/belt_and_meta.dart';
import '../../models/constellation_catalog.dart';
import '../../models/hero_build.dart';
import 'arena_renderer.dart';

/// Visual styling applied to melee slash arcs based on the hero's equipped
/// weapon relic or active class base weapon.
class SlashArcStyle {
  const SlashArcStyle({
    required this.primaryColor,
    required this.secondaryColor,
    this.strokeWidth = 3.0,
    this.isCrescent = false,
  });

  final Color primaryColor;
  final Color secondaryColor;
  final double strokeWidth;
  final bool isCrescent;
}

class _PoseAnchors {
  const _PoseAnchors({
    required this.torso,
    required this.head,
    required this.hand,
    required this.foot,
    this.weaponAngle = 0.0,
    this.torsoTilt = 0.0,
  });

  final Offset torso;
  final Offset head;
  final Offset hand;
  final Offset foot;
  final double weaponAngle;
  final double torsoTilt;
}

/// Pure pixel-aligned 9-layer renderer composing the Taekwondo hero across all
/// 16 spritesheet poses, 9 classes, and 52 visual/equipment relics.
abstract final class HeroVisualComposer {
  static const List<String> allPoseKeys = [
    'idle',
    'idle2',
    'run1',
    'run2',
    'run3',
    'run4',
    'dash',
    'hurt',
    'kick1',
    'kick2',
    'kick3',
    'dash_kick',
    'special',
    'special2',
    'ki',
    'fury',
  ];

  static _PoseAnchors _anchorsFor(String poseKey) => switch (poseKey) {
    'idle2' => const _PoseAnchors(
      torso: Offset(0, -13),
      head: Offset(0, -22),
      hand: Offset(7, -14),
      foot: Offset(4, -2),
      weaponAngle: -0.15,
    ),
    'run1' => const _PoseAnchors(
      torso: Offset(1, -13),
      head: Offset(2, -22),
      hand: Offset(8, -14),
      foot: Offset(6, -3),
      weaponAngle: 0.25,
    ),
    'run2' => const _PoseAnchors(
      torso: Offset(1, -14),
      head: Offset(2, -23),
      hand: Offset(6, -16),
      foot: Offset(-4, -3),
      weaponAngle: 0.10,
    ),
    'run3' => const _PoseAnchors(
      torso: Offset(1, -13),
      head: Offset(2, -22),
      hand: Offset(9, -13),
      foot: Offset(-6, -2),
      weaponAngle: 0.30,
    ),
    'run4' => const _PoseAnchors(
      torso: Offset(0, -14),
      head: Offset(1, -23),
      hand: Offset(5, -15),
      foot: Offset(5, -4),
      weaponAngle: 0.05,
    ),
    'dash' => const _PoseAnchors(
      torso: Offset(3, -12),
      head: Offset(5, -20),
      hand: Offset(10, -12),
      foot: Offset(-8, -4),
      weaponAngle: 0.55,
      torsoTilt: 0.2,
    ),
    'hurt' => const _PoseAnchors(
      torso: Offset(-3, -12),
      head: Offset(-4, -21),
      hand: Offset(-8, -14),
      foot: Offset(4, -1),
      weaponAngle: -0.65,
    ),
    'kick1' => const _PoseAnchors(
      torso: Offset(-1, -13),
      head: Offset(-1, -22),
      hand: Offset(8, -16),
      foot: Offset(12, -10),
      weaponAngle: -0.25,
    ),
    'kick2' => const _PoseAnchors(
      torso: Offset(0, -14),
      head: Offset(0, -23),
      hand: Offset(10, -15),
      foot: Offset(13, -14),
      weaponAngle: -0.45,
    ),
    'kick3' => const _PoseAnchors(
      torso: Offset(1, -14),
      head: Offset(0, -23),
      hand: Offset(11, -18),
      foot: Offset(14, -16),
      weaponAngle: -0.60,
    ),
    'dash_kick' => const _PoseAnchors(
      torso: Offset(3, -13),
      head: Offset(4, -21),
      hand: Offset(10, -14),
      foot: Offset(14, -9),
      weaponAngle: 0.12,
    ),
    'special' => const _PoseAnchors(
      torso: Offset(0, -15),
      head: Offset(0, -24),
      hand: Offset(11, -20),
      foot: Offset(12, -12),
      weaponAngle: -0.95,
    ),
    'special2' => const _PoseAnchors(
      torso: Offset(0, -15),
      head: Offset(0, -24),
      hand: Offset(-10, -18),
      foot: Offset(-11, -11),
      weaponAngle: 0.90,
    ),
    'ki' => const _PoseAnchors(
      torso: Offset(2, -13),
      head: Offset(2, -22),
      hand: Offset(11, -14),
      foot: Offset(4, -1),
      weaponAngle: 0.0,
    ),
    'fury' => const _PoseAnchors(
      torso: Offset(0, -15),
      head: Offset(0, -25),
      hand: Offset(10, -21),
      foot: Offset(8, -6),
      weaponAngle: -1.1,
    ),
    _ => const _PoseAnchors(
      torso: Offset(0, -14),
      head: Offset(0, -23),
      hand: Offset(7, -15),
      foot: Offset(4, -1),
      weaponAngle: -0.10,
    ),
  };

  /// Computes melee slash arc colors/width based on equipped weapon or class.
  static SlashArcStyle slashStyleFor(HeroLoadout loadout) {
    final weaponRelic = ConstellationCatalog.relicById(loadout.weaponId);
    final cls = ConstellationCatalog.classById(loadout.activeClassId);
    final geometry = weaponRelic?.weaponGeometry ?? cls.baseWeaponGeometry;
    final primary = weaponRelic?.primaryColor ?? cls.accentColor;
    final secondary = weaponRelic?.secondaryColor ?? GameConstants.dobokWhite;

    return switch (geometry) {
      WeaponGeometry.sword || WeaponGeometry.halberd => SlashArcStyle(
        primaryColor: primary,
        secondaryColor: secondary,
        strokeWidth: geometry == WeaponGeometry.halberd ? 4.2 : 3.4,
        isCrescent: true,
      ),
      WeaponGeometry.fans => SlashArcStyle(
        primaryColor: primary,
        secondaryColor: secondary,
        strokeWidth: 3.6,
        isCrescent: true,
      ),
      WeaponGeometry.daggers => SlashArcStyle(
        primaryColor: primary,
        secondaryColor: secondary,
        strokeWidth: 2.3,
        isCrescent: true,
      ),
      WeaponGeometry.staff => SlashArcStyle(
        primaryColor: primary,
        secondaryColor: secondary,
        strokeWidth: 4.0,
        isCrescent: false,
      ),
      WeaponGeometry.gauntlets => SlashArcStyle(
        primaryColor: primary,
        secondaryColor: secondary,
        strokeWidth: 4.5,
        isCrescent: false,
      ),
      WeaponGeometry.orbs => SlashArcStyle(
        primaryColor: primary,
        secondaryColor: secondary,
        strokeWidth: 2.8,
        isCrescent: false,
      ),
      WeaponGeometry.greaves || WeaponGeometry.bare => SlashArcStyle(
        primaryColor: primary,
        secondaryColor: secondary,
        strokeWidth: 3.0,
        isCrescent: false,
      ),
    };
  }

  /// Resolves the tint used by dash afterimages, respecting Black Belt gold.
  static Color dashGhostTintFor(
    HeroLoadout loadout,
    BeltRank beltRank,
    bool facingRight,
  ) {
    if (beltRank.hasGoldenDashAura) {
      return GameConstants.imperialGold;
    }
    final aura = ConstellationCatalog.relicById(loadout.auraId);
    if (aura != null) {
      return aura.primaryColor;
    }
    final cls = ConstellationCatalog.classById(loadout.activeClassId);
    if (cls.id != HeroClassId.aprendiz) {
      return cls.accentColor;
    }
    return facingRight ? GameConstants.taegeukCrimson : GameConstants.royalBlue;
  }

  /// Draws the full 9-layer pixel-art hero anchored at `(0, 0)` (feet center).
  static void paintHero({
    required Canvas canvas,
    required String poseKey,
    required HeroLoadout loadout,
    required BeltRank beltRank,
    required PixelAtlas? atlas,
    bool flipX = false,
    double opacity = 1.0,
    bool hitFlash = false,
    double animTime = 0.0,
  }) {
    final safeOpacity = opacity.clamp(0.0, 1.0);
    final cls = ConstellationCatalog.classById(loadout.activeClassId);
    final weaponRelic = ConstellationCatalog.relicById(loadout.weaponId);
    final armorRelic = ConstellationCatalog.relicById(loadout.armorId);
    final headgearRelic = ConstellationCatalog.relicById(loadout.headgearId);
    final backRelic = ConstellationCatalog.relicById(loadout.backId);
    final auraRelic = ConstellationCatalog.relicById(loadout.auraId);
    final anchors = _anchorsFor(poseKey);

    final effectiveArmorPrimary = armorRelic?.primaryColor ?? cls.baseArmorColor;
    final effectiveArmorSecondary = armorRelic?.secondaryColor ?? cls.accentColor;
    final effectiveWeaponGeom =
        weaponRelic?.weaponGeometry ?? cls.baseWeaponGeometry;
    final effectiveWeaponPrimary = weaponRelic?.primaryColor ?? cls.accentColor;
    final effectiveWeaponSecondary =
        weaponRelic?.secondaryColor ?? GameConstants.dobokWhite;

    canvas.save();
    if (flipX) {
      canvas.scale(-1.0, 1.0);
    }

    // Layer 1: Rear Aura.
    if (auraRelic != null) {
      _drawAuraBack(canvas, auraRelic, animTime, safeOpacity);
    }

    // Layer 2: Back Relic (cape, wings, trigram ring, banner, ribbons).
    if (backRelic != null) {
      _drawBackRelic(canvas, backRelic, anchors, animTime, safeOpacity);
    }

    // Layer 3: Base hero sprite (or crisp pixel-art fallback).
    final heroFrame = atlas?.heroFrame(poseKey);
    if (heroFrame != null) {
      // Draw unflipped in this already-flipped canvas coordinate frame.
      heroFrame.draw(
        canvas,
        Vector2.zero(),
        flipX: false,
        opacity: safeOpacity,
        tint: hitFlash ? GameConstants.dobokWhite : null,
        tintBlendMode: BlendMode.srcATop,
      );
    } else {
      _drawFallbackBody(
        canvas,
        anchors: anchors,
        armorColor: hitFlash ? GameConstants.dobokWhite : effectiveArmorPrimary,
        accentColor: effectiveArmorSecondary,
        opacity: safeOpacity,
      );
    }

    // Layer 4: Armor / Dobok overlay (pauldrons, chest trim, hem accent).
    if (!hitFlash && (armorRelic != null || cls.id != HeroClassId.aprendiz)) {
      _drawArmorOverlay(
        canvas,
        anchors: anchors,
        primary: effectiveArmorPrimary,
        secondary: effectiveArmorSecondary,
        heavy:
            armorRelic?.id.contains('couraca') == true ||
            armorRelic?.id.contains('armadura') == true ||
            cls.id == HeroClassId.guardiaoFerro,
        opacity: safeOpacity,
      );
    }

    // Layer 5: Belt overlay modulated by BeltRank.
    if (!hitFlash) {
      final beltFrame = atlas?.beltFrame(poseKey);
      if (beltFrame != null) {
        beltFrame.draw(
          canvas,
          Vector2.zero(),
          flipX: false,
          opacity: safeOpacity,
          tint: beltRank.beltColor,
          tintBlendMode: BlendMode.modulate,
        );
      } else {
        _drawFallbackBelt(canvas, anchors, beltRank.beltColor, safeOpacity);
      }
    }

    // Layer 6: Headgear silhouette (6 distinct Korean designs).
    if (headgearRelic != null && !hitFlash) {
      _drawHeadgear(canvas, headgearRelic, anchors, animTime, safeOpacity);
    }

    // Layer 7: Equipped Weapon Relic or Class Base Weapon (all 9 geometries).
    if (effectiveWeaponGeom != WeaponGeometry.bare && !hitFlash) {
      _drawWeapon(
        canvas,
        geometry: effectiveWeaponGeom,
        primary: effectiveWeaponPrimary,
        secondary: effectiveWeaponSecondary,
        anchors: anchors,
        animTime: animTime,
        opacity: safeOpacity,
      );
    }

    // Layer 8: Front Aura particles/eyes.
    if (auraRelic != null && !hitFlash) {
      _drawAuraFront(canvas, auraRelic, anchors, animTime, safeOpacity);
    }

    // Layer 9: Crisp Hit-Flash rim overlay.
    if (hitFlash) {
      _pxRect(
        canvas,
        -7,
        -26,
        14,
        24,
        GameConstants.dobokWhite.withValues(alpha: safeOpacity * 0.55),
      );
    }

    canvas.restore();
  }

  static void _pxRect(
    Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    Color color,
  ) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false
      ..filterQuality = FilterQuality.none;
    canvas.drawRect(
      Rect.fromLTWH(
        x.roundToDouble(),
        y.roundToDouble(),
        max(1.0, w.roundToDouble()),
        max(1.0, h.roundToDouble()),
      ),
      paint,
    );
  }

  static void _drawFallbackBody(
    Canvas canvas,
    {
    required _PoseAnchors anchors,
    required Color armorColor,
    required Color accentColor,
    required double opacity,
  }) {
    final ink = GameConstants.inkBlack.withValues(alpha: opacity);
    final skin = const Color(0xFFF0C69E).withValues(alpha: opacity);
    final dobok = armorColor.withValues(alpha: opacity);
    final trim = accentColor.withValues(alpha: opacity);

    // Legs (with extended kick foot).
    _pxRect(canvas, -4, -9, 3, 9, dobok);
    _pxRect(canvas, -4, -1, 4, 2, ink);
    _pxRect(
      canvas,
      anchors.foot.dx - 2,
      min(-6.0, anchors.foot.dy - 3),
      4,
      max(4.0, (anchors.foot.dy - -6.0).abs()),
      dobok,
    );
    _pxRect(canvas, anchors.foot.dx - 1, anchors.foot.dy - 1, 4, 2, ink);

    // Torso dobok + V-collar trim.
    final tx = anchors.torso.dx;
    final ty = anchors.torso.dy;
    _pxRect(canvas, tx - 5, ty - 5, 10, 10, ink);
    _pxRect(canvas, tx - 4, ty - 4, 8, 8, dobok);
    _pxRect(canvas, tx - 1, ty - 4, 2, 4, trim);

    // Arms.
    _pxRect(canvas, tx - 6, ty - 3, 2, 6, dobok);
    _pxRect(canvas, anchors.hand.dx - 2, anchors.hand.dy - 1, 3, 3, skin);

    // Head & dark hair tuft.
    final hx = anchors.head.dx;
    final hy = anchors.head.dy;
    _pxRect(canvas, hx - 4, hy - 5, 8, 8, ink);
    _pxRect(canvas, hx - 3, hy - 4, 6, 6, skin);
    _pxRect(canvas, hx - 3, hy - 5, 6, 2, ink);
    _pxRect(canvas, hx + 1, hy - 2, 1, 1, ink);
  }

  static void _drawFallbackBelt(
    Canvas canvas,
    _PoseAnchors anchors,
    Color beltColor,
    double opacity,
  ) {
    final c = beltColor.withValues(alpha: opacity);
    final tx = anchors.torso.dx;
    final ty = anchors.torso.dy;
    _pxRect(canvas, tx - 5, ty + 3, 10, 2, c);
    _pxRect(canvas, tx + 1, ty + 5, 2, 3, c);
    _pxRect(canvas, tx + 4, ty + 5, 1, 2, c);
  }

  static void _drawArmorOverlay(
    Canvas canvas, {
    required _PoseAnchors anchors,
    required Color primary,
    required Color secondary,
    required bool heavy,
    required double opacity,
  }) {
    final p = primary.withValues(alpha: opacity * 0.90);
    final s = secondary.withValues(alpha: opacity);
    final tx = anchors.torso.dx;
    final ty = anchors.torso.dy;

    // Collar / chest lacquer plate.
    _pxRect(canvas, tx - 4, ty - 4, 8, heavy ? 5 : 3, p);
    _pxRect(canvas, tx - 2, ty - 4, 4, 2, s);
    _pxRect(canvas, tx - 4, ty + 1, 8, 1, s);

    if (heavy) {
      // Broad Joseon shoulder pauldrons.
      _pxRect(canvas, tx - 7, ty - 5, 3, 4, p);
      _pxRect(canvas, tx - 7, ty - 5, 3, 1, s);
      _pxRect(canvas, tx + 4, ty - 5, 3, 4, p);
      _pxRect(canvas, tx + 4, ty - 5, 3, 1, s);
    } else {
      // Trim bands along shoulders.
      _pxRect(canvas, tx - 5, ty - 4, 2, 2, s);
      _pxRect(canvas, tx + 3, ty - 4, 2, 2, s);
    }
  }

  static void _drawHeadgear(
    Canvas canvas,
    GearRelicDefinition relic,
    _PoseAnchors anchors,
    double animTime,
    double opacity,
  ) {
    final p = relic.primaryColor.withValues(alpha: opacity);
    final s = relic.secondaryColor.withValues(alpha: opacity);
    final hx = anchors.head.dx;
    final hy = anchors.head.dy;
    final wave = sin(animTime * 7.0) > 0 ? 1.0 : 0.0;

    switch (relic.id) {
      case 'h_geon_chapeu_gat':
        // Classic Joseon wide-brimmed black bamboo Gat hat.
        _pxRect(canvas, hx - 9, hy - 5, 18, 2, p);
        _pxRect(canvas, hx - 4, hy - 10, 8, 5, p);
        _pxRect(canvas, hx - 3, hy - 9, 6, 1, s);
      case 'h_ri_elmo_tigre_baekho':
        // Fierce white/gold Baekho tiger helm with ear crests.
        _pxRect(canvas, hx - 5, hy - 7, 10, 5, p);
        _pxRect(canvas, hx - 5, hy - 9, 2, 2, s);
        _pxRect(canvas, hx + 3, hy - 9, 2, 2, s);
        _pxRect(canvas, hx - 2, hy - 6, 4, 2, s);
      case 'h_gam_coroa_imperial_silla':
        // Tall Silla gold crown with jade pendants.
        _pxRect(canvas, hx - 4, hy - 7, 8, 2, p);
        _pxRect(canvas, hx - 3, hy - 11, 2, 4, p);
        _pxRect(canvas, hx - 1, hy - 12, 2, 5, p);
        _pxRect(canvas, hx + 1, hy - 11, 2, 4, p);
        _pxRect(canvas, hx - 4, hy - 5, 1, 3, s);
        _pxRect(canvas, hx + 3, hy - 5, 1, 3, s);
      case 'h_gam_mascara_sombria':
        // Shadow mask across lower face with glowing slit eyes.
        _pxRect(canvas, hx - 4, hy - 4, 8, 5, p);
        _pxRect(canvas, hx, hy - 2, 3, 1, s);
      case 'h_gon_diadema_jade':
        // Jade circlet with central gem.
        _pxRect(canvas, hx - 4, hy - 5, 8, 2, p);
        _pxRect(canvas, hx - 1, hy - 6, 2, 2, s);
      case 'h_geon_bandana_carmesim':
      default:
        // Bandana with fluttering rear ribbons.
        _pxRect(canvas, hx - 4, hy - 5, 8, 2, p);
        _pxRect(canvas, hx - 7, hy - 5 + wave, 3, 2, p);
        _pxRect(canvas, hx - 10, hy - 4 - wave, 3, 2, s);
    }
  }

  static void _drawBackRelic(
    Canvas canvas,
    GearRelicDefinition relic,
    _PoseAnchors anchors,
    double animTime,
    double opacity,
  ) {
    final p = relic.primaryColor.withValues(alpha: opacity);
    final s = relic.secondaryColor.withValues(alpha: opacity);
    final tx = anchors.torso.dx;
    final ty = anchors.torso.dy;
    final flutter = (sin(animTime * 8.0) * 1.5).roundToDouble();

    switch (relic.id) {
      case 'b_gon_anel_trigramas':
        // Spinning halo ring with 4 cardinal trigram ticks behind shoulders.
        final radius = 12.0;
        for (var i = 0; i < 4; i++) {
          final a = animTime * 1.6 + i * pi * 0.5;
          final x = tx + cos(a) * radius;
          final y = ty - 2 + sin(a) * radius;
          _pxRect(canvas, x - 2, y - 1, 4, 2, i.isEven ? p : s);
        }
        canvas.drawCircle(
          Offset(tx, ty - 2),
          radius,
          Paint()
            ..color = s.withValues(alpha: opacity * 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..isAntiAlias = false,
        );
      case 'b_gon_estandarte_dojang':
        // Tall vertical martial banner strapped to back.
        _pxRect(canvas, tx - 8, ty - 18, 2, 24, s);
        _pxRect(canvas, tx - 16, ty - 17, 8, 12, p);
        _pxRect(canvas, tx - 14, ty - 14, 4, 4, s);
        _pxRect(canvas, tx - 16, ty - 5 + flutter, 3, 3, p);
      case 'b_gam_asas_vento':
        // Translucent wind wings fanning behind torso.
        final wingLift = sin(animTime * 6.0) * 2.0;
        _pxRect(canvas, tx - 13, ty - 10 + wingLift, 8, 3, p);
        _pxRect(canvas, tx - 15, ty - 7 + wingLift, 9, 3, s.withValues(alpha: opacity * 0.8));
        _pxRect(canvas, tx - 12, ty - 4 + wingLift, 6, 3, p.withValues(alpha: opacity * 0.7));
      case 'b_geon_fitas_guerra':
        // Twin floating war ribbons.
        _pxRect(canvas, tx - 9, ty - 6, 5, 2, p);
        _pxRect(canvas, tx - 13, ty - 4 + flutter, 5, 2, s);
        _pxRect(canvas, tx - 11, ty - 1 - flutter, 5, 2, p);
      case 'b_ri_manto_chamas':
      case 'b_ri_capa_imperial':
      default:
        // Flowing royal/ember cape.
        _pxRect(canvas, tx - 9, ty - 5, 6, 13, p);
        _pxRect(canvas, tx - 12 + flutter * 0.5, ty - 1, 5, 10, p);
        _pxRect(canvas, tx - 11 + flutter * 0.5, ty + 7, 6, 2, s);
    }
  }

  static void _drawWeapon(
    Canvas canvas, {
    required WeaponGeometry geometry,
    required Color primary,
    required Color secondary,
    required _PoseAnchors anchors,
    required double animTime,
    required double opacity,
  }) {
    final p = primary.withValues(alpha: opacity);
    final s = secondary.withValues(alpha: opacity);
    final ink = GameConstants.inkBlack.withValues(alpha: opacity);

    switch (geometry) {
      case WeaponGeometry.bare:
        break;
      case WeaponGeometry.greaves:
        // Glowing combat greaves wrapped around active leg/shin.
        final fx = anchors.foot.dx;
        final fy = anchors.foot.dy;
        _pxRect(canvas, fx - 2, fy - 4, 4, 5, p);
        _pxRect(canvas, fx - 1, fy - 3, 2, 2, s);
        _pxRect(canvas, -4, -5, 3, 4, p);
      case WeaponGeometry.gauntlets:
        // Heavy iron/thunder gauntlets over active fist.
        final hx = anchors.hand.dx;
        final hy = anchors.hand.dy;
        _pxRect(canvas, hx - 2, hy - 2, 5, 5, ink);
        _pxRect(canvas, hx - 1, hy - 1, 4, 3, p);
        _pxRect(canvas, hx + 1, hy - 1, 1, 2, s);
      case WeaponGeometry.sword:
        canvas.save();
        canvas.translate(anchors.hand.dx.roundToDouble(), anchors.hand.dy.roundToDouble());
        canvas.rotate(anchors.weaponAngle);
        _pxRect(canvas, -1, -2, 3, 4, ink);
        _pxRect(canvas, 0, -1, 13, 2, p);
        _pxRect(canvas, 2, -2, 10, 1, s);
        _pxRect(canvas, 13, -2, 2, 2, s);
        canvas.restore();
      case WeaponGeometry.fans:
        // Open Korean Buchae war fan.
        canvas.save();
        canvas.translate(anchors.hand.dx.roundToDouble(), anchors.hand.dy.roundToDouble());
        canvas.rotate(anchors.weaponAngle - 0.25);
        _pxRect(canvas, 0, -4, 7, 8, p);
        _pxRect(canvas, 2, -5, 5, 10, s);
        _pxRect(canvas, 4, -3, 3, 6, p);
        _pxRect(canvas, -1, 0, 4, 1, ink);
        canvas.restore();
      case WeaponGeometry.daggers:
        // Twin crescent moon daggers.
        canvas.save();
        canvas.translate(anchors.hand.dx.roundToDouble(), anchors.hand.dy.roundToDouble());
        canvas.rotate(anchors.weaponAngle);
        _pxRect(canvas, 0, -1, 8, 2, s);
        _pxRect(canvas, 1, -2, 5, 1, p);
        canvas.restore();
        _pxRect(canvas, anchors.torso.dx - 9, anchors.torso.dy + 1, 5, 2, s);
      case WeaponGeometry.staff:
        // Long bamboo/iron Bo staff angled across body.
        canvas.save();
        canvas.translate(anchors.hand.dx.roundToDouble() - 1, anchors.hand.dy.roundToDouble());
        canvas.rotate(anchors.weaponAngle - 0.2);
        _pxRect(canvas, -11, -1, 24, 2, p);
        _pxRect(canvas, -11, -1, 3, 2, s);
        _pxRect(canvas, 10, -1, 3, 2, s);
        canvas.restore();
      case WeaponGeometry.halberd:
        // Polearm with broad crescent blade.
        canvas.save();
        canvas.translate(anchors.hand.dx.roundToDouble() - 1, anchors.hand.dy.roundToDouble());
        canvas.rotate(anchors.weaponAngle - 0.25);
        _pxRect(canvas, -10, -1, 24, 2, p);
        _pxRect(canvas, 11, -6, 6, 7, s);
        _pxRect(canvas, 13, -7, 3, 2, p);
        canvas.restore();
      case WeaponGeometry.orbs:
        // Orbiting spiritual Ki orbs.
        for (var i = 0; i < 2; i++) {
          final a = animTime * 3.8 + i * pi;
          final ox = anchors.torso.dx + cos(a) * 12.0;
          final oy = anchors.torso.dy - 2.0 + sin(a) * 5.0;
          _pxRect(canvas, ox - 2, oy - 2, 4, 4, p);
          _pxRect(canvas, ox - 1, oy - 1, 2, 2, s);
        }
    }
  }

  static void _drawAuraBack(
    Canvas canvas,
    GearRelicDefinition aura,
    double animTime,
    double opacity,
  ) {
    final pulse = 0.26 + 0.14 * sin(animTime * 5.0);
    final p = aura.primaryColor.withValues(alpha: opacity * pulse);
    final s = aura.secondaryColor.withValues(alpha: opacity * (pulse + 0.10));

    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -1), width: 24, height: 10),
      Paint()
        ..color = p
        ..isAntiAlias = false,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -1), width: 28, height: 12),
      Paint()
        ..color = s
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..isAntiAlias = false,
    );
  }

  static void _drawAuraFront(
    Canvas canvas,
    GearRelicDefinition aura,
    _PoseAnchors anchors,
    double animTime,
    double opacity,
  ) {
    final p = aura.primaryColor.withValues(alpha: opacity * 0.9);
    final s = aura.secondaryColor.withValues(alpha: opacity);

    if (aura.id == 'au_ri_olhos_carmesins') {
      _pxRect(canvas, anchors.head.dx + 1, anchors.head.dy - 2, 2, 1, s);
    }

    final count = aura.id == 'au_gon_aura_taegeuk_suprema' ? 4 : 3;
    for (var i = 0; i < count; i++) {
      final a = animTime * 2.8 + i * (2.0 * pi / count);
      final rx = 13.0;
      final ry = 4.0;
      final x = cos(a) * rx;
      final y = -13.0 + sin(a * 1.5) * 8.0 + sin(a) * ry * 0.25;
      _pxRect(canvas, x - 1, y - 1, 2, 2, i.isEven ? s : p);
    }
  }
}
