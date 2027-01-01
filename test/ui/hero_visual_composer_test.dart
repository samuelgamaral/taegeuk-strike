import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/game/components/hero_visual_composer.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/models/constellation_catalog.dart';
import 'package:taegeuk_strike/models/hero_build.dart';
import 'package:taegeuk_strike/ui/hero_visual_preview.dart';

const List<String> _allPoseKeys = [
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

void _recordPaint({
  required HeroLoadout loadout,
  required String poseKey,
  BeltRank beltRank = BeltRank.white,
  bool flipX = false,
  double opacity = 1.0,
  bool hitFlash = false,
  double animTime = 0.42,
}) {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  HeroVisualComposer.paintHero(
    canvas: canvas,
    poseKey: poseKey,
    loadout: loadout,
    beltRank: beltRank,
    atlas: null,
    flipX: flipX,
    opacity: opacity,
    hitFlash: hitFlash,
    animTime: animTime,
  );
  final picture = recorder.endRecording();
  picture.dispose();
}

void main() {
  group('HeroVisualComposer', () {
    test('paints all 16 poses for bare aprendiz, all 9 classes, and all 52 relics', () {
      // Bare aprendiz across all 16 poses with flipX/opacity/hitFlash combinations.
      for (final pose in _allPoseKeys) {
        for (final flipX in [false, true]) {
          for (final opacity in [0.5, 1.0]) {
            for (final hitFlash in [false, true]) {
              expect(
                () => _recordPaint(
                  loadout: HeroLoadout.initial(),
                  poseKey: pose,
                  beltRank: BeltRank.black,
                  flipX: flipX,
                  opacity: opacity,
                  hitFlash: hitFlash,
                ),
                returnsNormally,
              );
            }
          }
        }
      }

      // All 9 classes across all 16 poses.
      for (final cls in HeroClassId.values) {
        for (final pose in _allPoseKeys) {
          expect(
            () => _recordPaint(
              loadout: HeroLoadout(activeClassId: cls),
              poseKey: pose,
              beltRank: BeltRank.red,
              flipX: pose.hashCode.isEven,
            ),
            returnsNormally,
            reason: 'Failed for class ${cls.name} pose $pose',
          );
        }
      }

      // All 52 relics individually equipped across all 16 poses.
      expect(ConstellationCatalog.relics, hasLength(52));
      for (final relic in ConstellationCatalog.relics) {
        final loadout = HeroLoadout.initial().withSlot(relic.slot, relic.id);
        for (final pose in _allPoseKeys) {
          expect(
            () => _recordPaint(
              loadout: loadout,
              poseKey: pose,
              beltRank: BeltRank.blue,
              flipX: pose == 'kick2',
              opacity: pose == 'hurt' ? 0.5 : 1.0,
              hitFlash: pose == 'dash',
            ),
            returnsNormally,
            reason: 'Failed for relic ${relic.id} pose $pose',
          );
        }
      }
    });

    test('slashStyleFor returns distinct sector colors for sword, greaves, staff, and orbs', () {
      final swordStyle = HeroVisualComposer.slashStyleFor(
        const HeroLoadout(activeClassId: HeroClassId.laminaHwarang),
      );
      final greavesStyle = HeroVisualComposer.slashStyleFor(
        const HeroLoadout(activeClassId: HeroClassId.lutadorTrovao),
      );
      final staffStyle = HeroVisualComposer.slashStyleFor(
        const HeroLoadout(activeClassId: HeroClassId.mongeBastao),
      );
      final orbsStyle = HeroVisualComposer.slashStyleFor(
        const HeroLoadout(activeClassId: HeroClassId.invocadorKi),
      );

      final colors = {
        swordStyle.primaryColor,
        greavesStyle.primaryColor,
        staffStyle.primaryColor,
        orbsStyle.primaryColor,
      };
      expect(colors.length, 4);
      expect(swordStyle.isCrescent, isTrue);
    });

    test('dashGhostTintFor respects Black Belt golden dash and relic accents', () {
      expect(
        HeroVisualComposer.dashGhostTintFor(
          HeroLoadout.initial(),
          BeltRank.black,
          true,
        ),
        const Color(0xFFF2B705),
      );
      final redAura = HeroVisualComposer.dashGhostTintFor(
        const HeroLoadout(auraId: 'au_ri_aura_chamas'),
        BeltRank.white,
        true,
      );
      final blueDefault = HeroVisualComposer.dashGhostTintFor(
        HeroLoadout.initial(),
        BeltRank.white,
        false,
      );
      expect(redAura, isNot(blueDefault));
    });
  });

  group('HeroVisualPreview widget', () {
    testWidgets('renders idle and kick3 inside 96x96 without overflow or exceptions', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 96,
                    height: 96,
                    child: HeroVisualPreview(
                      loadout: HeroLoadout(
                        activeClassId: HeroClassId.laminaHwarang,
                        headgearId: 'h_geon_chapeu_gat',
                        backId: 'b_gon_anel_trigramas',
                        auraId: 'au_ri_aura_chamas',
                      ),
                      beltRank: BeltRank.red,
                      poseKey: 'idle',
                    ),
                  ),
                  SizedBox(
                    width: 96,
                    height: 96,
                    child: HeroVisualPreview(
                      loadout: HeroLoadout(
                        activeClassId: HeroClassId.guardiaoFerro,
                        weaponId: 'w_gon_alabarda_tigre_branco',
                        headgearId: 'h_ri_elmo_tigre_baekho',
                        backId: 'b_gon_estandarte_dojang',
                        auraId: 'au_gon_aura_taegeuk_suprema',
                      ),
                      beltRank: BeltRank.black,
                      poseKey: 'kick3',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      expect(find.byType(HeroVisualPreview), findsNWidgets(2));
    });
  });
}
