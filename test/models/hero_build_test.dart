import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/core/constants.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/models/constellation_catalog.dart';
import 'package:taegeuk_strike/models/constellation_tree.dart';
import 'package:taegeuk_strike/models/hero_build.dart';

void main() {
  final tree = ConstellationTree.instance;

  group('HeroLoadout & MetaProgress v2 Constellation', () {
    test('unlocking all 16 armors passively does NOT stack stats; only equipped relic applies (Review Focus #1)', () {
      final armorNodes = tree.nodes
          .where(
            (n) =>
                n.kind == ConstellationNodeKind.relic &&
                ConstellationCatalog.relicById(n.gearId)!.slot == GearSlot.armor,
          )
          .toList();
      expect(armorNodes.length, 16);

      // Unlock root + all 16 armor node IDs directly (simulating unlocked tree).
      final unlockedIds = <int>{0, ...armorNodes.map((n) => n.id)};
      final unequippedMeta = MetaProgress(
        unlockedNodeIds: unlockedIds,
        insignias: 500,
      );
      final baseStats = ConstellationStatsResolver.resolve(
        unequippedMeta,
        tree: tree,
      );
      expect(baseStats.bonusMaxHp, 0);
      expect(baseStats.damageReduction, 0.0);
      expect(baseStats.startingShield, 0);

      // Equip first armor (Dobok das Nuvens: +14 HP)
      final firstArmorId = armorNodes.first.gearId!;
      final firstArmorDef = ConstellationCatalog.relicById(firstArmorId)!;
      final equippedOne = unequippedMeta.equipRelic(
        GearSlot.armor,
        firstArmorId,
        tree: tree,
      );
      final statsOne = ConstellationStatsResolver.resolve(
        equippedOne,
        tree: tree,
      );
      expect(statsOne.bonusMaxHp, firstArmorDef.modifiers.bonusMaxHp);
      expect(statsOne.damageReduction, closeTo(firstArmorDef.modifiers.damageReduction, 1e-6));

      // Switch to Couraça Suprema Baekho (+40 HP, +12% DR, +25 shield) -> replaces, never stacks!
      const baekhoId = 'a_gon_couraca_baekho';
      final equippedTwo = equippedOne.equipRelic(
        GearSlot.armor,
        baekhoId,
        tree: tree,
      );
      final statsTwo = ConstellationStatsResolver.resolve(
        equippedTwo,
        tree: tree,
      );
      expect(statsTwo.bonusMaxHp, 40);
      expect(statsTwo.damageReduction, closeTo(0.12, 1e-6));
      expect(statsTwo.startingShield, 25);
    });

    test('even with ALL 1000 nodes unlocked and max relics equipped, every §7.2 hard cap holds (Review Focus #1)', () {
      final allIds = {for (var i = 0; i < 1000; i++) i};
      final maxed = MetaProgress(
        unlockedNodeIds: allIds,
        loadout: const HeroLoadout(
          activeClassId: HeroClassId.guardiaoFerro,
          weaponId: 'w_ri_espada_imperial_dragao',
          armorId: 'a_gon_couraca_baekho',
          headgearId: 'h_geon_chapeu_gat',
          backId: 'b_gon_anel_trigramas',
          auraId: 'au_gon_aura_taegeuk_suprema',
        ),
      );
      final stats = ConstellationStatsResolver.resolve(maxed, tree: tree);

      expect(maxed.beltRank, BeltRank.black);
      expect(stats.moveSpeedMultiplier, lessThanOrEqualTo(GameConstants.maxMoveSpeedMultiplier));
      expect(stats.attackCadenceMultiplier, lessThanOrEqualTo(GameConstants.maxAttackCadenceMultiplier));
      expect(stats.baseDashCharges, lessThanOrEqualTo(3)); // +1 Vento Celeste => cap 4
      expect(stats.maxKiCharges, lessThanOrEqualTo(GameConstants.maxKiChargesCap));
      expect(stats.revivesPerRun, lessThanOrEqualTo(GameConstants.maxRevivesCap));
      expect(stats.damageReduction, lessThanOrEqualTo(GameConstants.maxDamageReduction));
      expect(stats.critChance, lessThanOrEqualTo(GameConstants.maxCritChance));
      expect(stats.meleeRangeMultiplier, lessThanOrEqualTo(GameConstants.maxMeleeRangeMultiplier));
      expect(stats.startingShield, lessThanOrEqualTo(GameConstants.startingShieldCap));
      expect(stats.specialCooldownMultiplier, greaterThanOrEqualTo(1.0 - GameConstants.maxCooldownReduction - 1e-9));
      expect(stats.kiCooldownMultiplier, greaterThanOrEqualTo(1.0 - GameConstants.maxCooldownReduction - 1e-9));
      expect(stats.dashCooldownMultiplier, greaterThanOrEqualTo(1.0 - GameConstants.maxCooldownReduction - 1e-9));
    });

    test('unlockNode enforces adjacency/balance, unlockPath buys shortest path atomically, and respecTree refunds 100% (Review Focus #2)', () {
      final start = MetaProgress(insignias: 100);
      final classNode = tree.nodes.firstWhere(
        (n) =>
            n.kind == ConstellationNodeKind.classUnlock &&
            n.classId == HeroClassId.laminaHwarang,
      );

      // Cannot unlock distant node directly without path.
      expect(start.unlockNode(classNode.id, tree: tree), same(start));

      // Cannot buy node 1 without enough insignias.
      final broke = MetaProgress(insignias: 0);
      expect(broke.unlockNode(1, tree: tree), same(broke));

      // Buy adjacent node 1 directly.
      final step1 = start.unlockNode(1, tree: tree);
      expect(step1.unlockedNodeIds.contains(1), isTrue);
      expect(step1.insignias, 99);

      // Buy shortest path to Lâmina Hwarang atomically.
      final path = tree.findShortestPath(step1.unlockedNodeIds, classNode.id);
      final pathCost = path.fold<int>(
        0,
        (sum, id) => sum + tree.nodeById(id)!.cost,
      );
      final withClass = step1.unlockPath(classNode.id, tree: tree);
      expect(withClass.unlockedNodeIds.contains(classNode.id), isTrue);
      expect(withClass.insignias, 99 - pathCost);

      // Equip class and verify loadout.
      final equipped = withClass.equipClass(
        HeroClassId.laminaHwarang,
        tree: tree,
      );
      expect(equipped.loadout.activeClassId, HeroClassId.laminaHwarang);

      // Respec refunds 100% and resets loadout to aprendiz with cleared slots.
      final afterRespec = equipped.respecTree(tree: tree);
      expect(afterRespec.unlockedNodeIds, {0});
      expect(afterRespec.insignias, 100);
      expect(afterRespec.loadout.activeClassId, HeroClassId.aprendiz);
      expect(afterRespec.loadout.weaponId, isNull);
      expect(afterRespec.loadout.armorId, isNull);
      expect(afterRespec.loadout.headgearId, isNull);
      expect(afterRespec.loadout.backId, isNull);
      expect(afterRespec.loadout.auraId, isNull);
    });

    test('MetaProgress.fromJson sanitizes locked class or relic in corrupted loadout (Review Focus #2)', () {
      final json = MetaProgress.initial().toJson();
      json['loadout'] = {
        'activeClassId': HeroClassId.guardiaoFerro.name,
        'weaponId': 'w_ri_espada_imperial_dragao',
        'armorId': 'a_gon_couraca_baekho',
        'headgearId': 'h_geon_chapeu_gat',
        'backId': 'b_ri_capa_imperial',
        'auraId': 'au_gon_aura_taegeuk_suprema',
      };
      final decoded = MetaProgress.fromJson(json);
      expect(decoded.loadout.activeClassId, HeroClassId.aprendiz);
      expect(decoded.loadout.weaponId, isNull);
      expect(decoded.loadout.armorId, isNull);
      expect(decoded.loadout.headgearId, isNull);
      expect(decoded.loadout.backId, isNull);
      expect(decoded.loadout.auraId, isNull);
    });
  });
}
