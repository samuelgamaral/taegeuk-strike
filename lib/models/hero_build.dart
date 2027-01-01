import 'dart:math';

import '../core/constants.dart';
import 'belt_and_meta.dart';
import 'constellation_catalog.dart';
import 'constellation_tree.dart';

/// Equippable class and visual/relic loadout persisted on [MetaProgress] v2.
class HeroLoadout {
  const HeroLoadout({
    this.activeClassId = HeroClassId.aprendiz,
    this.weaponId,
    this.armorId,
    this.headgearId,
    this.backId,
    this.auraId,
  });

  factory HeroLoadout.initial() => const HeroLoadout();

  final HeroClassId activeClassId;
  final String? weaponId;
  final String? armorId;
  final String? headgearId;
  final String? backId;
  final String? auraId;

  String? relicIdFor(GearSlot slot) => switch (slot) {
    GearSlot.weapon => weaponId,
    GearSlot.armor => armorId,
    GearSlot.headgear => headgearId,
    GearSlot.back => backId,
    GearSlot.aura => auraId,
  };

  HeroLoadout withSlot(GearSlot slot, String? relicId) => switch (slot) {
    GearSlot.weapon => copyWith(weaponId: relicId, clearWeapon: relicId == null),
    GearSlot.armor => copyWith(armorId: relicId, clearArmor: relicId == null),
    GearSlot.headgear =>
      copyWith(headgearId: relicId, clearHeadgear: relicId == null),
    GearSlot.back => copyWith(backId: relicId, clearBack: relicId == null),
    GearSlot.aura => copyWith(auraId: relicId, clearAura: relicId == null),
  };

  HeroLoadout copyWith({
    HeroClassId? activeClassId,
    String? weaponId,
    bool clearWeapon = false,
    String? armorId,
    bool clearArmor = false,
    String? headgearId,
    bool clearHeadgear = false,
    String? backId,
    bool clearBack = false,
    String? auraId,
    bool clearAura = false,
  }) {
    return HeroLoadout(
      activeClassId: activeClassId ?? this.activeClassId,
      weaponId: clearWeapon ? null : (weaponId ?? this.weaponId),
      armorId: clearArmor ? null : (armorId ?? this.armorId),
      headgearId: clearHeadgear ? null : (headgearId ?? this.headgearId),
      backId: clearBack ? null : (backId ?? this.backId),
      auraId: clearAura ? null : (auraId ?? this.auraId),
    );
  }

  /// Drops any class or relic that is unknown, mismatched by slot, or not
  /// unlocked in [unlockedNodeIds].
  HeroLoadout sanitized(Set<int> unlockedNodeIds, ConstellationTree tree) {
    var safeClass = activeClassId;
    if (safeClass != HeroClassId.aprendiz) {
      final nodeId = tree.classNodeId(safeClass);
      if (nodeId == null || !unlockedNodeIds.contains(nodeId)) {
        safeClass = HeroClassId.aprendiz;
      }
    }

    String? checkRelic(String? id, GearSlot expectedSlot) {
      if (id == null) return null;
      final def = ConstellationCatalog.relicById(id);
      if (def == null || def.slot != expectedSlot) return null;
      final nodeId = tree.relicNodeId(id);
      if (nodeId == null || !unlockedNodeIds.contains(nodeId)) return null;
      return id;
    }

    return HeroLoadout(
      activeClassId: safeClass,
      weaponId: checkRelic(weaponId, GearSlot.weapon),
      armorId: checkRelic(armorId, GearSlot.armor),
      headgearId: checkRelic(headgearId, GearSlot.headgear),
      backId: checkRelic(backId, GearSlot.back),
      auraId: checkRelic(auraId, GearSlot.aura),
    );
  }

  Map<String, dynamic> toJson() => {
    'activeClassId': activeClassId.name,
    'weaponId': weaponId,
    'armorId': armorId,
    'headgearId': headgearId,
    'backId': backId,
    'auraId': auraId,
  };

  factory HeroLoadout.fromJson(Map<String, dynamic> json) {
    HeroClassId parseClass(Object? raw) {
      if (raw is String) {
        for (final value in HeroClassId.values) {
          if (value.name == raw) return value;
        }
      }
      return HeroClassId.aprendiz;
    }

    String? parseStr(Object? raw) => raw is String && raw.isNotEmpty ? raw : null;

    return HeroLoadout(
      activeClassId: parseClass(json['activeClassId']),
      weaponId: parseStr(json['weaponId']),
      armorId: parseStr(json['armorId']),
      headgearId: parseStr(json['headgearId']),
      backId: parseStr(json['backId']),
      auraId: parseStr(json['auraId']),
    );
  }
}

/// Aggregated, cap-enforced stats computed from the 1,000-node tree, active
/// class, equipped relics only, and automatic [BeltRank].
class HeroBuildStats {
  const HeroBuildStats({
    this.activeClassId = HeroClassId.aprendiz,
    this.bonusMaxHp = 0,
    this.damageMultiplier = 1.0,
    this.moveSpeedMultiplier = 1.0,
    this.attackCadenceMultiplier = 1.0,
    this.meleeRangeMultiplier = 1.0,
    this.meleeArcBonusRadians = 0.0,
    this.knockbackMultiplier = 1.0,
    this.critChance = 0.0,
    this.damageReduction = 0.0,
    this.baseDashCharges = GameConstants.baseDashCharges,
    this.dashDistanceMultiplier = 1.0,
    this.maxKiCharges = GameConstants.kiBaseCharges,
    this.kiDamageMultiplier = 1.0,
    this.specialCooldownMultiplier = 1.0,
    this.kiCooldownMultiplier = 1.0,
    this.dashCooldownMultiplier = 1.0,
    this.startingShield = 0,
    this.revivesPerRun = 0,
    this.furyGainMultiplier = 1.0,
    this.counterDamageBonusExtra = 0.0,
    this.specialRadiusMultiplier = 1.0,
    this.insigniaBonus = 0.0,
    this.perfectDodgeGraceDuration = GameConstants.dashIFrameGrace,
    this.hasGuardBreakKick3 = false,
    this.hasThunderDashArc = false,
    this.hasWindGustKick3 = false,
    this.hasKiPierce = false,
    this.hasStaffGuardBonus = false,
    this.kick3RangeBonusMultiplier = 1.0,
  });

  static const HeroBuildStats baseline = HeroBuildStats();

  final HeroClassId activeClassId;
  final int bonusMaxHp;
  final double damageMultiplier;
  final double moveSpeedMultiplier;
  final double attackCadenceMultiplier;
  final double meleeRangeMultiplier;
  final double meleeArcBonusRadians;
  final double knockbackMultiplier;
  final double critChance;
  final double damageReduction;
  final int baseDashCharges;
  final double dashDistanceMultiplier;
  final int maxKiCharges;
  final double kiDamageMultiplier;
  final double specialCooldownMultiplier;
  final double kiCooldownMultiplier;
  final double dashCooldownMultiplier;
  final int startingShield;
  final int revivesPerRun;
  final double furyGainMultiplier;
  final double counterDamageBonusExtra;
  final double specialRadiusMultiplier;
  final double insigniaBonus;
  final double perfectDodgeGraceDuration;
  final bool hasGuardBreakKick3;
  final bool hasThunderDashArc;
  final bool hasWindGustKick3;
  final bool hasKiPierce;
  final bool hasStaffGuardBonus;
  final double kick3RangeBonusMultiplier;
}

/// Pure resolver summing ONLY:
/// 1. Unlocked `minor` and `notable` node modifiers (never unequipped relics).
/// 2. Active class modifiers (`loadout.activeClassId`).
/// 3. Currently equipped relic modifiers (validated against `unlockedNodeIds`).
/// 4. Automatic [BeltRank] mastery passives.
abstract final class ConstellationStatsResolver {
  static HeroBuildStats resolve(MetaProgress meta, {ConstellationTree? tree}) {
    final activeTree = tree ?? ConstellationTree.instance;
    final unlocked = meta.unlockedNodeIds;
    final loadout = meta.loadout.sanitized(unlocked, activeTree);

    var acc = StatModifiers.zero;

    // 1. Passive global modifiers from minor and notable nodes only.
    for (final nodeId in unlocked) {
      final node = activeTree.nodeById(nodeId);
      if (node == null) continue;
      if (node.kind == ConstellationNodeKind.minor ||
          node.kind == ConstellationNodeKind.notable) {
        acc = acc + node.statModifiers;
      }
    }

    // 2. Active class modifiers.
    final activeClass = ConstellationCatalog.classById(loadout.activeClassId);
    acc = acc + activeClass.modifiers;

    // 3. Equipped relics ONLY (no passive stacking across unequipped relics).
    for (final slot in GearSlot.values) {
      final relicId = loadout.relicIdFor(slot);
      final relic = ConstellationCatalog.relicById(relicId);
      if (relic != null) {
        acc = acc + relic.modifiers;
      }
    }

    // 4. Belt mastery passives (kept distinct from tree multipliers).
    final belt = meta.beltRank;
    final moveMult = (1.0 + acc.moveSpeedPercent + belt.moveSpeedBonus).clamp(
      0.75,
      GameConstants.maxMoveSpeedMultiplier,
    );
    final cadenceMult = (1.0 + acc.attackSpeedPercent).clamp(
      0.70,
      GameConstants.maxAttackCadenceMultiplier,
    );
    final rangeMult = (1.0 + acc.meleeRangePercent).clamp(
      0.75,
      GameConstants.maxMeleeRangeMultiplier,
    );
    final generalCdr = acc.cooldownReduction.clamp(
      0.0,
      GameConstants.maxCooldownReduction,
    );
    final specialCdr = (generalCdr + acc.specialCooldownReduction).clamp(
      0.0,
      GameConstants.maxCooldownReduction,
    );
    final kiCdr = (generalCdr + acc.kiCooldownReduction).clamp(
      0.0,
      GameConstants.maxCooldownReduction,
    );

    final isSombra = loadout.activeClassId == HeroClassId.sombraAdagas;
    final isMestre = loadout.activeClassId == HeroClassId.mestreTaegeuk;

    return HeroBuildStats(
      activeClassId: loadout.activeClassId,
      bonusMaxHp: max(0, acc.bonusMaxHp),
      damageMultiplier: max(0.5, 1.0 + acc.damagePercent),
      moveSpeedMultiplier: moveMult,
      attackCadenceMultiplier: cadenceMult,
      meleeRangeMultiplier: rangeMult,
      meleeArcBonusRadians: acc.meleeArcDegrees * pi / 180.0,
      knockbackMultiplier: max(0.5, 1.0 + acc.knockbackPercent),
      critChance: (acc.critChance + belt.critChance).clamp(
        0.0,
        GameConstants.maxCritChance,
      ),
      damageReduction: acc.damageReduction.clamp(
        0.0,
        GameConstants.maxDamageReduction,
      ),
      baseDashCharges: (GameConstants.baseDashCharges + acc.dashCharges).clamp(
        1,
        GameConstants.maxBaseDashChargesCap,
      ),
      dashDistanceMultiplier: max(0.8, 1.0 + acc.dashDistancePercent),
      maxKiCharges: (GameConstants.kiBaseCharges + acc.kiCharges).clamp(
        GameConstants.kiBaseCharges,
        GameConstants.maxKiChargesCap,
      ),
      kiDamageMultiplier: max(0.5, 1.0 + acc.kiDamagePercent),
      specialCooldownMultiplier: 1.0 - specialCdr,
      kiCooldownMultiplier: 1.0 - kiCdr,
      dashCooldownMultiplier: 1.0 - generalCdr,
      startingShield: acc.startingShield.clamp(
        0,
        GameConstants.startingShieldCap,
      ),
      revivesPerRun: acc.revives.clamp(0, GameConstants.maxRevivesCap),
      furyGainMultiplier: max(0.5, 1.0 + acc.furyGainPercent + belt.furyGainBonus),
      counterDamageBonusExtra: max(0.0, acc.counterDamagePercent),
      specialRadiusMultiplier: max(0.8, 1.0 + acc.specialRadiusPercent),
      insigniaBonus: max(0.0, acc.insigniaBonus + belt.insigniaBonus),
      // Sombra das Adagas: +25% total Perfect Dodge window (0.19s * 0.25 = +0.0475s grace).
      perfectDodgeGraceDuration: isSombra
          ? GameConstants.dashIFrameGrace +
                (GameConstants.dashDuration + GameConstants.dashIFrameGrace) *
                    0.25
          : GameConstants.dashIFrameGrace,
      hasGuardBreakKick3: loadout.activeClassId == HeroClassId.guardiaoFerro,
      hasThunderDashArc: loadout.activeClassId == HeroClassId.lutadorTrovao,
      hasWindGustKick3: loadout.activeClassId == HeroClassId.dancarinoVento,
      hasKiPierce: loadout.activeClassId == HeroClassId.invocadorKi,
      hasStaffGuardBonus: loadout.activeClassId == HeroClassId.mongeBastao,
      kick3RangeBonusMultiplier: isMestre ? 1.15 : 1.0,
    );
  }
}
