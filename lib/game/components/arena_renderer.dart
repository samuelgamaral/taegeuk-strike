import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flutter/painting.dart'
    show FontWeight, Shadow, TextDirection, TextPainter, TextSpan, TextStyle;

import '../../core/constants.dart';
import '../../models/boon.dart';
import '../../models/run_state.dart';
import '../../simulation/arena_geometry.dart';

/// Shared nearest-neighbor pixel-art paint builder (`FilterQuality.none`, no AA).
Paint createPixelPaint({
  double opacity = 1.0,
  Color? tint,
  BlendMode tintBlendMode = BlendMode.modulate,
}) {
  final paint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  if (opacity < 1.0) {
    paint.color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
  }
  if (tint != null) {
    paint.colorFilter = ColorFilter.mode(tint, tintBlendMode);
  }
  return paint;
}

/// Exact pixel rectangle and anchor inside a packed sprite sheet, parsed from
/// `assets/images/atlas_manifest.json` using absolute `x, y, w, h` coordinates.
class AtlasFrame {
  AtlasFrame({
    required this.image,
    required this.srcRect,
    required Vector2 anchor,
  }) : anchor = anchor.clone();

  final Image image;
  final Rect srcRect;
  final Vector2 anchor;

  double get width => srcRect.width;
  double get height => srcRect.height;

  /// Draws this pixel-art frame with its anchor placed at [position] using
  /// strict nearest-neighbor sampling and zero anti-aliasing.
  void draw(
    Canvas canvas,
    Vector2 position, {
    bool flipX = false,
    double scale = 1.0,
    double opacity = 1.0,
    Color? tint,
    BlendMode tintBlendMode = BlendMode.modulate,
  }) {
    final paint = createPixelPaint(
      opacity: opacity,
      tint: tint,
      tintBlendMode: tintBlendMode,
    );
    final drawW = srcRect.width * scale;
    final drawH = srcRect.height * scale;
    final ax = anchor.x * scale;
    final ay = anchor.y * scale;
    final px = position.x.roundToDouble();
    final py = position.y.roundToDouble();

    if (flipX) {
      canvas.save();
      canvas.translate(px, py);
      canvas.scale(-1.0, 1.0);
      canvas.drawImageRect(
        image,
        srcRect,
        Rect.fromLTWH(-ax, -ay, drawW, drawH),
        paint,
      );
      canvas.restore();
    } else {
      canvas.drawImageRect(
        image,
        srcRect,
        Rect.fromLTWH(px - ax, py - ay, drawW, drawH),
        paint,
      );
    }
  }

  /// Draws this tile/prop frame filling [dstRect] with nearest-neighbor filtering.
  void drawInRect(
    Canvas canvas,
    Rect dstRect, {
    double opacity = 1.0,
    Color? tint,
    BlendMode tintBlendMode = BlendMode.modulate,
  }) {
    canvas.drawImageRect(
      image,
      srcRect,
      dstRect,
      createPixelPaint(
        opacity: opacity,
        tint: tint,
        tintBlendMode: tintBlendMode,
      ),
    );
  }
}

/// Manifest-backed atlas lookup reading absolute `x, y, w, h` rects for all
/// character frames, dynamic belt masks, bosses, tiles, and props.
class PixelAtlas {
  PixelAtlas._({
    required this.heroFrames,
    required this.beltFrames,
    required this.enemyFrames,
    required this.regions,
  });

  final Map<String, AtlasFrame> heroFrames;
  final Map<String, AtlasFrame> beltFrames;
  final Map<String, Map<String, AtlasFrame>> enemyFrames;
  final Map<String, AtlasFrame> regions;

  static PixelAtlas parse({
    required Image heroImage,
    required Image beltOverlayImage,
    required Image enemiesImage,
    required Image tilesAndPropsImage,
    required String manifestJson,
  }) {
    final root = jsonDecode(manifestJson) as Map<String, dynamic>;

    AtlasFrame parseFrame(Image image, Map<String, dynamic> data) {
      final x = (data['x'] as num).toDouble();
      final y = (data['y'] as num).toDouble();
      final w = (data['w'] as num).toDouble();
      final h = (data['h'] as num).toDouble();
      final rawAnchor = data['anchor'];
      final anchor = rawAnchor is List && rawAnchor.length >= 2
          ? Vector2(
              (rawAnchor[0] as num).toDouble(),
              (rawAnchor[1] as num).toDouble(),
            )
          : Vector2(w * 0.5, h);
      return AtlasFrame(
        image: image,
        srcRect: Rect.fromLTWH(x, y, w, h),
        anchor: anchor,
      );
    }

    final heroMap = <String, AtlasFrame>{};
    final heroRaw =
        (root['hero_sheet'] as Map<String, dynamic>)['frames']
            as Map<String, dynamic>;
    for (final entry in heroRaw.entries) {
      heroMap[entry.key] = parseFrame(
        heroImage,
        entry.value as Map<String, dynamic>,
      );
    }

    final beltMap = <String, AtlasFrame>{};
    final beltRaw =
        (root['hero_belt_overlay'] as Map<String, dynamic>)['frames']
            as Map<String, dynamic>;
    for (final entry in beltRaw.entries) {
      beltMap[entry.key] = parseFrame(
        beltOverlayImage,
        entry.value as Map<String, dynamic>,
      );
    }

    // Parse enemies_sheet strictly via absolute x, y, w, h coordinates because
    // boss rows reset `row` to 0 while `y` jumps to 160, 208, 256.
    final enemyMap = <String, Map<String, AtlasFrame>>{};
    final entitiesRaw =
        (root['enemies_sheet'] as Map<String, dynamic>)['entities']
            as Map<String, dynamic>;
    for (final entityEntry in entitiesRaw.entries) {
      final framesRaw =
          (entityEntry.value as Map<String, dynamic>)['frames']
              as Map<String, dynamic>;
      final frames = <String, AtlasFrame>{};
      for (final frameEntry in framesRaw.entries) {
        frames[frameEntry.key] = parseFrame(
          enemiesImage,
          frameEntry.value as Map<String, dynamic>,
        );
      }
      enemyMap[entityEntry.key] = frames;
    }

    final regionsMap = <String, AtlasFrame>{};
    final regionsRaw =
        (root['tiles_and_props'] as Map<String, dynamic>)['regions']
            as Map<String, dynamic>;
    for (final entry in regionsRaw.entries) {
      regionsMap[entry.key] = parseFrame(
        tilesAndPropsImage,
        entry.value as Map<String, dynamic>,
      );
    }

    return PixelAtlas._(
      heroFrames: heroMap,
      beltFrames: beltMap,
      enemyFrames: enemyMap,
      regions: regionsMap,
    );
  }

  AtlasFrame? heroFrame(String name) => heroFrames[name];

  AtlasFrame? beltFrame(String name) => beltFrames[name];

  AtlasFrame? enemyFrame(String entity, String frame) =>
      enemyFrames[entity]?[frame];

  AtlasFrame? region(String name) => regions[name];
}

/// Visual prop archetypes placed in the arena with Y-sorted priority.
enum ArenaPropKind {
  pillar,
  lanternRed,
  lanternBlue,
  brazier,
  jangseung,
  bambooCluster,
  altarBelts,
  beltRack,
  recordsBoard,
  portalTaegeuk,
  teaStall,
  shrineStone,
  gate,
}

/// Y-sorted Korean architectural prop, Dojang station, merchant stall, shrine,
/// or reward gate.
class YSorterPropComponent extends PositionComponent {
  YSorterPropComponent({
    required this.kind,
    required Vector2 position,
    required this.atlas,
    this.variant = 0,
    this.doorOption,
    this.isOpen = false,
    this.isHighlighted = false,
    this.showSolidShadow = false,
    this.microLabel,
  }) : super(position: position.clone());

  /// Short always-visible landmark label (hidden while the interact pill shows).
  final String? microLabel;
  static final Map<String, TextPainter> _microLabelCache = {};

  static TextPainter microLabelPainter(String text, {Color? color}) {
    final key = '$text|${color?.toARGB32() ?? 0}';
    return _microLabelCache.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color ?? GameConstants.dobokWhite,
            fontSize: 6.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            shadows: const [
              Shadow(color: GameConstants.inkBlack, offset: Offset(0.8, 0.8)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  final ArenaPropKind kind;
  final PixelAtlas? atlas;
  final int variant;
  final DoorOption? doorOption;
  bool isOpen;
  bool isHighlighted;
  final bool showSolidShadow;

  double _animTime = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _animTime += dt;
    priority = position.y.round();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final frameToggle = ((_animTime * 4.5).floor() + variant) % 2;

    // Ground contact shadow anchored under the prop's feet.
    final shadowRx = switch (kind) {
      ArenaPropKind.gate ||
      ArenaPropKind.portalTaegeuk ||
      ArenaPropKind.teaStall => 24.0,
      ArenaPropKind.altarBelts ||
      ArenaPropKind.recordsBoard ||
      ArenaPropKind.shrineStone => 17.0,
      ArenaPropKind.pillar || ArenaPropKind.bambooCluster => 14.0,
      _ => 10.0,
    };
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 1),
        width: shadowRx * 2.0,
        height: showSolidShadow ? 12.0 : 9.0,
      ),
      Paint()..color = const Color(0x59141824),
    );

    if (microLabel != null && !isHighlighted) {
      final mp = microLabelPainter(microLabel!);
      final bg = Rect.fromCenter(
        center: const Offset(0, 9),
        width: mp.width + 6,
        height: mp.height + 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bg, const Radius.circular(2)),
        Paint()..color = GameConstants.uiLacquer.withValues(alpha: 0.7),
      );
      mp.paint(canvas, Offset(-mp.width * 0.5, bg.top + 1));
    }

    if (isHighlighted) {
      final pulse = 0.55 + 0.35 * sin(_animTime * 6.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(0, 1),
          width: (shadowRx + 8.0) * 2.0,
          height: 18.0,
        ),
        Paint()
          ..color = GameConstants.imperialGold.withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }

    final regionKey = switch (kind) {
      ArenaPropKind.pillar => 'pillar_crimson',
      ArenaPropKind.lanternRed =>
        frameToggle == 0 ? 'lantern_red_0' : 'lantern_red_1',
      ArenaPropKind.lanternBlue =>
        frameToggle == 0 ? 'lantern_blue_0' : 'lantern_blue_1',
      ArenaPropKind.brazier => frameToggle == 0 ? 'brazier_0' : 'brazier_1',
      ArenaPropKind.jangseung => variant.isEven ? 'jangseung_0' : 'jangseung_1',
      ArenaPropKind.bambooCluster =>
        variant.isEven ? 'bamboo_cluster_0' : 'bamboo_cluster_1',
      ArenaPropKind.altarBelts => 'altar_belts',
      ArenaPropKind.beltRack => 'belt_rack',
      ArenaPropKind.recordsBoard => 'records_board',
      ArenaPropKind.portalTaegeuk =>
        frameToggle == 0 ? 'portal_taegeuk_0' : 'portal_taegeuk_1',
      ArenaPropKind.teaStall => 'tea_stall',
      ArenaPropKind.shrineStone => 'shrine_stone',
      ArenaPropKind.gate => isOpen ? 'korean_gate_open' : 'korean_gate_closed',
    };

    final frame = atlas?.region(regionKey);
    if (frame != null) {
      // Draw sprite bottom-anchored at local origin (0, 0).
      final dst = Rect.fromLTWH(
        (-frame.width * 0.5).roundToDouble(),
        (-frame.height + 4.0).roundToDouble(),
        frame.width,
        frame.height,
      );
      frame.drawInRect(canvas, dst);
    } else {
      _drawFallbackProp(canvas);
    }

    // Soft glowing light halo around lanterns, braziers, and Taegeuk portal.
    if (kind == ArenaPropKind.lanternRed) {
      canvas.drawCircle(
        const Offset(0, -18),
        14.0 + frameToggle * 2.0,
        Paint()..color = GameConstants.taegeukCrimson.withValues(alpha: 0.14),
      );
    } else if (kind == ArenaPropKind.lanternBlue) {
      canvas.drawCircle(
        const Offset(0, -18),
        14.0 + frameToggle * 2.0,
        Paint()..color = GameConstants.royalBlue.withValues(alpha: 0.14),
      );
    } else if (kind == ArenaPropKind.brazier) {
      canvas.drawCircle(
        const Offset(0, -18),
        18.0 + frameToggle * 3.0,
        Paint()..color = GameConstants.imperialGold.withValues(alpha: 0.18),
      );
    } else if (kind == ArenaPropKind.portalTaegeuk) {
      canvas.drawCircle(
        const Offset(0, -20),
        26.0 + frameToggle * 2.0,
        Paint()..color = GameConstants.royalBlue.withValues(alpha: 0.14),
      );
    }

    // Render floating reward crest/icon above Korean exit gates.
    if (kind == ArenaPropKind.gate && doorOption != null) {
      _drawGateCrest(canvas, doorOption!);
    }
  }

  void _drawGateCrest(Canvas canvas, DoorOption door) {
    final bobY = -56.0 + sin(_animTime * 3.8 + variant) * 2.2;
    final crestKey = switch (door.rewardType) {
      DoorRewardType.trigramBoon => switch (door.trigram) {
        Trigram.geon => 'trigram_geon',
        Trigram.ri => 'trigram_ri',
        Trigram.gam => 'trigram_gam',
        Trigram.gon => 'trigram_gon',
        null => 'trigram_geon',
      },
      DoorRewardType.ginsengTea => 'icon_ginseng',
      DoorRewardType.won => 'icon_won',
      DoorRewardType.insignias => 'icon_insignia',
      DoorRewardType.scrollUpgrade => 'icon_scroll',
      DoorRewardType.merchant => 'icon_won',
      DoorRewardType.finalBoss => 'trigram_ri',
    };

    final badgeColor =
        door.trigram?.color ??
        switch (door.rewardType) {
          DoorRewardType.ginsengTea => GameConstants.dancheongJade,
          DoorRewardType.won => GameConstants.imperialGold,
          DoorRewardType.insignias => GameConstants.imperialGold,
          DoorRewardType.scrollUpgrade => GameConstants.royalBlue,
          DoorRewardType.merchant => GameConstants.dancheongJade,
          DoorRewardType.finalBoss => GameConstants.taegeukCrimson,
          DoorRewardType.trigramBoon => GameConstants.imperialGold,
        };

    canvas.drawCircle(
      Offset(0, bobY),
      11.0,
      Paint()..color = GameConstants.uiLacquer,
    );
    canvas.drawCircle(
      Offset(0, bobY),
      11.0,
      Paint()
        ..color = badgeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isOpen ? 2.0 : 1.2,
    );

    final crest = atlas?.region(crestKey);
    if (crest != null) {
      crest.drawInRect(
        canvas,
        Rect.fromCenter(center: Offset(0, bobY), width: 16, height: 16),
      );
    }
  }

  void _drawFallbackProp(Canvas canvas) {
    final color = switch (kind) {
      ArenaPropKind.pillar => GameConstants.taegeukCrimson,
      ArenaPropKind.lanternRed => GameConstants.taegeukCrimson,
      ArenaPropKind.lanternBlue => GameConstants.royalBlue,
      ArenaPropKind.brazier => GameConstants.imperialGold,
      ArenaPropKind.bambooCluster => GameConstants.dancheongJade,
      ArenaPropKind.portalTaegeuk => GameConstants.royalBlue,
      _ => const Color(0xFF7D5A3B),
    };
    canvas.drawRect(
      const Rect.fromLTWH(-10, -28, 20, 28),
      Paint()..color = color,
    );
  }
}

/// Renders the full-bleed tiled Korean biome floor, outer architectural frame
/// (`>= 680x420` so ultrawide 21:9 cameras never expose void), Taegeuk center
/// medallion, Dancheong wall trim, and cycling floor spike traps.
class ArenaFloorRenderer extends PositionComponent {
  ArenaFloorRenderer({
    required this.biome,
    required this.bounds,
    required this.atlas,
    required this.isFloorSpikeActive,
    required this.isFloorSpikeWarning,
  }) : super(priority: -10000);

  final Biome biome;
  final ArenaBounds bounds;
  final PixelAtlas? atlas;
  final bool Function() isFloorSpikeActive;
  final bool Function() isFloorSpikeWarning;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final outer = Rect.fromLTWH(0, 0, bounds.outerWidth, bounds.outerHeight);
    final play = bounds.playableRect;

    // 1. Solid Korean backdrop fallback so zero void is ever visible.
    final outerColor = switch (biome) {
      Biome.dojang => const Color(0xFF2B1C16),
      Biome.hanokCourtyard => const Color(0xFF2F2625),
      Biome.bambooForest => const Color(0xFF142A22),
      Biome.mountainTemple => const Color(0xFF1B2230),
    };
    canvas.drawRect(outer, Paint()..color = outerColor);

    final (floorPrefix, wallPrefix, trimPrefix) = switch (biome) {
      Biome.dojang => ('dojang_wood_', 'dojang_wall_', 'dojang_trim_'),
      Biome.hanokCourtyard => (
        'hanok_terracotta_',
        'hanok_wall_',
        'hanok_edge_',
      ),
      Biome.bambooForest => ('bamboo_moss_', 'bamboo_wall_', 'bamboo_dirt_'),
      Biome.mountainTemple => (
        'mountain_slate_',
        'mountain_wall_',
        'mountain_frost_',
      ),
    };

    const tileSize = 16.0;
    final cols = (bounds.outerWidth / tileSize).ceil();
    final rows = (bounds.outerHeight / tileSize).ceil();

    // 2. Tile outer wall/surround + playable courtyard interior.
    for (var gy = 0; gy < rows; gy++) {
      final y = gy * tileSize;
      for (var gx = 0; gx < cols; gx++) {
        final x = gx * tileSize;
        final cx = x + tileSize * 0.5;
        final cy = y + tileSize * 0.5;
        final insidePlay = play.contains(Offset(cx, cy));
        final onTopWallBand =
            cy < play.top &&
            cy >= play.top - 48.0 &&
            cx >= play.left - 16.0 &&
            cx <= play.right + 16.0;
        final onSideOrBottomBorder =
            !insidePlay &&
            cx >= play.left - 16.0 &&
            cx <= play.right + 16.0 &&
            cy >= play.top - 16.0 &&
            cy <= play.bottom + 16.0;

        final hash = ((gx * 73856093) ^ (gy * 19349663)).abs();
        String key;
        if (insidePlay) {
          key = '$floorPrefix${hash % 4}';
        } else if (onTopWallBand) {
          key = '$wallPrefix${hash % 2}';
        } else if (onSideOrBottomBorder) {
          key = '$trimPrefix${hash % 2}';
        } else {
          key = '$wallPrefix${hash % 2}';
        }

        final tile = atlas?.region(key);
        final dst = Rect.fromLTWH(x, y, tileSize, tileSize);
        if (tile != null) {
          tile.drawInRect(
            canvas,
            dst,
            tint: !insidePlay && !onTopWallBand && !onSideOrBottomBorder
                ? const Color(0xFF99A0B0)
                : null,
          );
        } else if (insidePlay) {
          canvas.drawRect(
            dst,
            Paint()
              ..color = (gx + gy).isEven
                  ? const Color(0xFFB88B58)
                  : const Color(0xFFAE804E),
          );
        }
      }
    }

    // 3. Traditional Dancheong cornice / Hanok roof edge above the north wall.
    final northBorderY = (play.top - 44.0).roundToDouble();
    for (
      var x = (play.left - 16.0).roundToDouble();
      x < play.right + 16.0;
      x += 32.0
    ) {
      final isCorner = x <= play.left - 16.0 || x + 32.0 >= play.right + 16.0;
      final roofKey =
          (biome == Biome.hanokCourtyard || biome == Biome.mountainTemple)
          ? (isCorner ? 'hanok_roof_corner' : 'hanok_roof_tile')
          : ((x ~/ 32).isEven ? 'dancheong_border_h0' : 'dancheong_border_h1');
      atlas
          ?.region(roofKey)
          ?.drawInRect(
            canvas,
            Rect.fromLTWH(x, northBorderY - 12.0, 32.0, 16.0),
          );
      atlas
          ?.region(
            (x ~/ 32).isEven ? 'dancheong_border_h0' : 'dancheong_border_h1',
          )
          ?.drawInRect(
            canvas,
            Rect.fromLTWH(x, northBorderY + 4.0, 32.0, 16.0),
          );
    }

    // 4. Crisp inner playable border frame for unmistakable Wall-Slam readability.
    canvas.drawRect(
      play,
      Paint()
        ..color = GameConstants.inkBlack.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );
    canvas.drawRect(
      play.deflate(2.0),
      Paint()
        ..color =
            (biome == Biome.bambooForest
                    ? GameConstants.dancheongJade
                    : GameConstants.imperialGold)
                .withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 5. Center Taegeuk medallion emblem (Dojang, Hanok, Mountain Temple).
    if (biome != Biome.bambooForest) {
      final medSize = biome == Biome.mountainTemple ? 96.0 : 80.0;
      final medallion = atlas?.region('taegeuk_medallion');
      final dst = Rect.fromCenter(
        center: Offset(play.center.dx, play.center.dy),
        width: medSize,
        height: medSize,
      );
      if (medallion != null) {
        medallion.drawInRect(canvas, dst, opacity: 0.82);
      } else {
        canvas.drawCircle(
          Offset(play.center.dx, play.center.dy),
          medSize * 0.45,
          Paint()..color = GameConstants.taegeukCrimson.withValues(alpha: 0.25),
        );
      }
    }

    // 6. North wall decorative calligraphy banners in Dojang and Hanok.
    if (biome == Biome.dojang || biome == Biome.hanokCourtyard) {
      final bannerY = play.top - 36.0;
      atlas
          ?.region('calligraphy_banner_red')
          ?.drawInRect(
            canvas,
            Rect.fromLTWH(play.left + 32.0, bannerY, 16.0, 32.0),
          );
      atlas
          ?.region('calligraphy_banner_blue')
          ?.drawInRect(
            canvas,
            Rect.fromLTWH(play.right - 48.0, bannerY, 16.0, 32.0),
          );
    }

    // 7. Pulsing outer side bamboo groves for Bamboo Forest ambiance.
    if (biome == Biome.bambooForest) {
      for (var y = 32.0; y < bounds.outerHeight - 16.0; y += 44.0) {
        atlas
            ?.region('bamboo_stalk')
            ?.drawInRect(
              canvas,
              Rect.fromLTWH(play.left - 34.0, y, 16.0, 48.0),
            );
        atlas
            ?.region('bamboo_stalk')
            ?.drawInRect(
              canvas,
              Rect.fromLTWH(play.right + 18.0, y, 16.0, 48.0),
            );
      }
    }

    // 8. Mountain Temple frost corner eaves.
    if (biome == Biome.mountainTemple) {
      atlas
          ?.region('dancheong_eave_0')
          ?.drawInRect(
            canvas,
            Rect.fromLTWH(play.left - 24.0, play.top - 52.0, 32.0, 32.0),
          );
      atlas
          ?.region('dancheong_eave_1')
          ?.drawInRect(
            canvas,
            Rect.fromLTWH(play.right - 8.0, play.top - 52.0, 32.0, 32.0),
          );
    }

    // 9. Floor spike trap rectangles (clearly telegraphed cycle).
    final spikesActive = isFloorSpikeActive();
    final spikesWarning = isFloorSpikeWarning();
    final spikeFrame = atlas?.region(
      spikesActive ? 'proj_spikes_on' : 'proj_spikes_off',
    );
    for (final hazard in bounds.floorHazards) {
      if (spikesWarning && !spikesActive) {
        canvas.drawRect(
          hazard,
          Paint()..color = GameConstants.taegeukCrimson.withValues(alpha: 0.28),
        );
      }
      if (spikeFrame != null) {
        for (var x = hazard.left; x < hazard.right; x += 16.0) {
          for (var y = hazard.top; y < hazard.bottom; y += 16.0) {
            spikeFrame.drawInRect(
              canvas,
              Rect.fromLTWH(
                x,
                y,
                min(16.0, hazard.right - x),
                min(16.0, hazard.bottom - y),
              ),
            );
          }
        }
      } else {
        canvas.drawRect(
          hazard,
          Paint()
            ..color = spikesActive
                ? GameConstants.taegeukCrimson.withValues(alpha: 0.72)
                : GameConstants.inkBlack.withValues(alpha: 0.35),
        );
      }
      canvas.drawRect(
        hazard,
        Paint()
          ..color = spikesActive
              ? GameConstants.taegeukCrimson
              : (spikesWarning
                    ? GameConstants.imperialGold
                    : GameConstants.inkBlack.withValues(alpha: 0.5))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    // 10. Ground base footprint under solid pillar obstacles so players read
    // exact Wall-Slam collision boxes effortlessly.
    for (final obs in bounds.obstacles) {
      canvas.drawRect(
        obs,
        Paint()..color = GameConstants.inkBlack.withValues(alpha: 0.32),
      );
      canvas.drawRect(
        obs,
        Paint()
          ..color = GameConstants.imperialGold.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
  }
}
