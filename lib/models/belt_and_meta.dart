import 'dart:ui';

import '../core/constants.dart';
import 'constellation_catalog.dart';
import 'constellation_tree.dart';
import 'hero_build.dart';

/// Mastery belt ranks earned automatically from total unlocked Constellation
/// nodes (excluding root node `0`).
///
/// Thresholds (v2): Branca (0), Amarela (5), Verde (20), Azul (50),
/// Vermelha (120), Preta (250).
enum BeltRank {
  white(
    displayName: 'Faixa Branca',
    beltColor: GameConstants.dobokWhite,
    minTotalRanks: 0,
    moveSpeedBonus: 0.0,
    insigniaBonus: 0.0,
    furyGainBonus: 0.0,
    critChance: 0.0,
    hasGoldenDashAura: false,
    passiveDescription: 'Faixa inicial do Dojang.',
  ),
  yellow(
    displayName: 'Faixa Amarela',
    beltColor: GameConstants.imperialGold,
    minTotalRanks: 5,
    moveSpeedBonus: 0.05,
    insigniaBonus: 0.0,
    furyGainBonus: 0.0,
    critChance: 0.0,
    hasGoldenDashAura: false,
    passiveDescription: '+5% de velocidade de movimento.',
  ),
  green(
    displayName: 'Faixa Verde',
    beltColor: GameConstants.dancheongJade,
    minTotalRanks: 20,
    moveSpeedBonus: 0.05,
    insigniaBonus: 0.10,
    furyGainBonus: 0.0,
    critChance: 0.0,
    hasGoldenDashAura: false,
    passiveDescription: '+10% de Insígnias de Faixa ganhas.',
  ),
  blue(
    displayName: 'Faixa Azul',
    beltColor: GameConstants.royalBlue,
    minTotalRanks: 50,
    moveSpeedBonus: 0.05,
    insigniaBonus: 0.10,
    furyGainBonus: 0.10,
    critChance: 0.0,
    hasGoldenDashAura: false,
    passiveDescription: '+10% de velocidade de carga da Fúria Taegeuk.',
  ),
  red(
    displayName: 'Faixa Vermelha',
    beltColor: GameConstants.taegeukCrimson,
    minTotalRanks: 120,
    moveSpeedBonus: 0.05,
    insigniaBonus: 0.10,
    furyGainBonus: 0.10,
    critChance: 0.10,
    hasGoldenDashAura: false,
    passiveDescription: '+10% de chance de Golpe Crítico (1,5x).',
  ),
  black(
    displayName: 'Faixa Preta',
    beltColor: GameConstants.inkBlack,
    minTotalRanks: 250,
    moveSpeedBonus: 0.05,
    insigniaBonus: 0.10,
    furyGainBonus: 0.10,
    critChance: 0.20,
    hasGoldenDashAura: true,
    passiveDescription:
        '+20% de chance de Crítico (1,5x) e Aura Dourada no Dash.',
  );

  const BeltRank({
    required this.displayName,
    required this.beltColor,
    required this.minTotalRanks,
    required this.moveSpeedBonus,
    required this.insigniaBonus,
    required this.furyGainBonus,
    required this.critChance,
    required this.hasGoldenDashAura,
    required this.passiveDescription,
  });

  final String displayName;
  final Color beltColor;
  final int minTotalRanks;
  final double moveSpeedBonus;
  final double insigniaBonus;
  final double furyGainBonus;
  final double critChance;
  final bool hasGoldenDashAura;
  final String passiveDescription;

  static BeltRank fromTotalRanks(int totalRanks) {
    for (var i = BeltRank.values.length - 1; i >= 0; i--) {
      final rank = BeltRank.values[i];
      if (totalRanks >= rank.minTotalRanks) {
        return rank;
      }
    }
    return BeltRank.white;
  }
}

/// Legacy v1 Altar upgrade tracks preserved strictly for lossless `v1 -> v2`
/// save migration (full Insignia refund) and regression tests.
enum AltarUpgradeId {
  passoDuplo(
    maxLevel: 1,
    costs: [25],
    title: 'Passo Duplo',
    description: '+1 carga de Dash (máx. 3 com Vento Celeste).',
  ),
  vitalidade(
    maxLevel: 3,
    costs: [20, 45, 80],
    title: 'Vitalidade',
    description: '+15 / +30 / +45 de Vida Máxima.',
  ),
  potenciaDoChute(
    maxLevel: 3,
    costs: [25, 55, 95],
    title: 'Potência do Chute',
    description: '+10% / +20% / +30% de Dano Base.',
  ),
  fluxoDeKi(
    maxLevel: 2,
    costs: [35, 75],
    title: 'Fluxo de Ki',
    description: 'Nv. 1: +1 carga de Ki · Nv. 2: -20% recarga de Ki.',
  ),
  espiritoIndomavel(
    maxLevel: 2,
    costs: [50, 110],
    title: 'Espírito Indomável',
    description: '1 / 2 revives por run voltando com 40% de Vida.',
  );

  const AltarUpgradeId({
    required this.maxLevel,
    required this.costs,
    required this.title,
    required this.description,
  });

  final int maxLevel;
  final List<int> costs;
  final String title;
  final String description;

  /// Cost in Insignias to purchase the next level from [currentLevel], or null if maxed.
  int? costForNextLevel(int currentLevel) {
    if (currentLevel < 0 || currentLevel >= maxLevel) return null;
    return costs[currentLevel];
  }

  /// Total Insignias refunded for having purchased [level] levels of this track.
  int refundForLevel(int level) {
    final clamped = level.clamp(0, maxLevel);
    var total = 0;
    for (var i = 0; i < clamped; i++) {
      total += costs[i];
    }
    return total;
  }
}

/// Persistent Dojang progression (v2 schema: 1,000-node Constellation + HeroLoadout),
/// personal records, and audio/haptics preferences.
class MetaProgress {
  MetaProgress({
    this.schemaVersion = currentSchemaVersion,
    Set<int> unlockedNodeIds = const {0},
    HeroLoadout? loadout,
    Map<AltarUpgradeId, int> upgrades = const {},
    int insignias = 0,
    int totalRuns = 0,
    int totalWins = 0,
    int bestRoom = 0,
    this.bestClearSeconds,
    this.sfxEnabled = true,
    this.musicEnabled = true,
    this.hapticsEnabled = true,
  }) : unlockedNodeIds = Set.unmodifiable({
         0,
         for (final id in unlockedNodeIds)
           if (id >= 0 && id < ConstellationTree.totalNodes) id,
       }),
       upgrades = Map.unmodifiable({
         for (final id in AltarUpgradeId.values)
           id: (upgrades[id] ?? 0).clamp(0, id.maxLevel),
       }),
       insignias = insignias < 0 ? 0 : insignias,
       totalRuns = totalRuns < 0 ? 0 : totalRuns,
       totalWins = totalWins < 0 ? 0 : totalWins,
       bestRoom = bestRoom.clamp(0, GameConstants.totalRooms),
       loadout = (loadout ?? HeroLoadout.initial()).sanitized({
         0,
         for (final id in unlockedNodeIds)
           if (id >= 0 && id < ConstellationTree.totalNodes) id,
       }, ConstellationTree.instance);

  factory MetaProgress.initial() => MetaProgress();

  static const int currentSchemaVersion = 2;

  final int schemaVersion;
  final Set<int> unlockedNodeIds;
  final HeroLoadout loadout;

  /// Legacy v1 map retained temporarily as a migration/compatibility shim (Ruling 2).
  final Map<AltarUpgradeId, int> upgrades;

  final int insignias;
  final int totalRuns;
  final int totalWins;
  final int bestRoom;
  final double? bestClearSeconds;
  final bool sfxEnabled;
  final bool musicEnabled;
  final bool hapticsEnabled;

  /// Count of unlocked Constellation nodes excluding root node `0`.
  int get totalUnlockedNodes =>
      unlockedNodeIds.length > 1 ? unlockedNodeIds.length - 1 : 0;

  /// Alias used by legacy UI/tests until Task 7 updates all callers.
  int get totalUpgradeRanks => totalUnlockedNodes;

  BeltRank get beltRank => BeltRank.fromTotalRanks(totalUnlockedNodes);

  int spentInsignias({ConstellationTree? tree}) {
    final activeTree = tree ?? ConstellationTree.instance;
    var total = 0;
    for (final id in unlockedNodeIds) {
      if (id == 0) continue;
      final node = activeTree.nodeById(id);
      if (node != null) total += node.cost;
    }
    return total;
  }

  MetaProgress unlockNode(int nodeId, {ConstellationTree? tree}) {
    final activeTree = tree ?? ConstellationTree.instance;
    final node = activeTree.nodeById(nodeId);
    if (node == null) return this;
    if (unlockedNodeIds.contains(nodeId)) return this;
    if (!activeTree.isAdjacentToUnlocked(unlockedNodeIds, nodeId)) return this;
    if (insignias < node.cost) return this;

    final nextUnlocked = <int>{...unlockedNodeIds, nodeId};
    return copyWith(
      unlockedNodeIds: nextUnlocked,
      insignias: insignias - node.cost,
    );
  }

  MetaProgress unlockPath(int targetNodeId, {ConstellationTree? tree}) {
    final activeTree = tree ?? ConstellationTree.instance;
    final path = activeTree.findShortestPath(unlockedNodeIds, targetNodeId);
    if (path.isEmpty) return this;
    final totalCost = path.fold<int>(
      0,
      (sum, id) => sum + (activeTree.nodeById(id)?.cost ?? 0),
    );
    if (insignias < totalCost) return this;

    final nextUnlocked = <int>{...unlockedNodeIds, ...path};
    return copyWith(
      unlockedNodeIds: nextUnlocked,
      insignias: insignias - totalCost,
    );
  }

  MetaProgress respecTree({ConstellationTree? tree}) {
    final refund = spentInsignias(tree: tree);
    return copyWith(
      unlockedNodeIds: const {0},
      loadout: HeroLoadout.initial(),
      insignias: insignias + refund,
    );
  }

  MetaProgress equipClass(HeroClassId classId, {ConstellationTree? tree}) {
    final activeTree = tree ?? ConstellationTree.instance;
    if (classId != HeroClassId.aprendiz) {
      final nodeId = activeTree.classNodeId(classId);
      if (nodeId == null || !unlockedNodeIds.contains(nodeId)) return this;
    }
    return copyWith(loadout: loadout.copyWith(activeClassId: classId));
  }

  MetaProgress equipRelic(
    GearSlot slot,
    String? relicId, {
    ConstellationTree? tree,
  }) {
    final activeTree = tree ?? ConstellationTree.instance;
    if (relicId != null) {
      final def = ConstellationCatalog.relicById(relicId);
      if (def == null || def.slot != slot) return this;
      final nodeId = activeTree.relicNodeId(relicId);
      if (nodeId == null || !unlockedNodeIds.contains(nodeId)) return this;
    }
    return copyWith(loadout: loadout.withSlot(slot, relicId));
  }

  // --- Legacy v1 shims (Ruling 2: kept until Task 7 wires Constellation everywhere) ---
  int levelOf(AltarUpgradeId id) => (upgrades[id] ?? 0).clamp(0, id.maxLevel);

  int get baseDashCharges =>
      (GameConstants.baseDashCharges + levelOf(AltarUpgradeId.passoDuplo))
          .clamp(1, GameConstants.maxBaseDashChargesCap);

  int get bonusMaxHp => levelOf(AltarUpgradeId.vitalidade) * 15;

  double get damageMultiplier =>
      1.0 + levelOf(AltarUpgradeId.potenciaDoChute) * 0.10;

  int get maxKiCharges =>
      (GameConstants.kiBaseCharges +
              (levelOf(AltarUpgradeId.fluxoDeKi) >= 1 ? 1 : 0))
          .clamp(GameConstants.kiBaseCharges, GameConstants.maxKiChargesCap);

  double get kiCooldownMultiplier =>
      levelOf(AltarUpgradeId.fluxoDeKi) >= 2 ? 0.8 : 1.0;

  int get revivesPerRun => levelOf(AltarUpgradeId.espiritoIndomavel)
      .clamp(0, GameConstants.maxRevivesCap);

  int? nextCost(AltarUpgradeId id) => id.costForNextLevel(levelOf(id));

  bool canBuy(AltarUpgradeId id) {
    final cost = nextCost(id);
    return cost != null && insignias >= cost;
  }

  MetaProgress buyUpgrade(AltarUpgradeId id) {
    final cost = nextCost(id);
    if (cost == null || insignias < cost) {
      return this;
    }
    final nextUpgrades = Map<AltarUpgradeId, int>.from(upgrades);
    nextUpgrades[id] = levelOf(id) + 1;
    return copyWith(upgrades: nextUpgrades, insignias: insignias - cost);
  }
  // --- End legacy shims ---

  MetaProgress copyWith({
    int? schemaVersion,
    Set<int>? unlockedNodeIds,
    HeroLoadout? loadout,
    Map<AltarUpgradeId, int>? upgrades,
    int? insignias,
    int? totalRuns,
    int? totalWins,
    int? bestRoom,
    double? bestClearSeconds,
    bool clearBestClearSeconds = false,
    bool? sfxEnabled,
    bool? musicEnabled,
    bool? hapticsEnabled,
  }) {
    return MetaProgress(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      unlockedNodeIds: unlockedNodeIds ?? this.unlockedNodeIds,
      loadout: loadout ?? this.loadout,
      upgrades: upgrades ?? this.upgrades,
      insignias: insignias ?? this.insignias,
      totalRuns: totalRuns ?? this.totalRuns,
      totalWins: totalWins ?? this.totalWins,
      bestRoom: bestRoom ?? this.bestRoom,
      bestClearSeconds: clearBestClearSeconds
          ? null
          : (bestClearSeconds ?? this.bestClearSeconds),
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      musicEnabled: musicEnabled ?? this.musicEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }

  Map<String, dynamic> toJson() {
    final sortedNodes = unlockedNodeIds.toList()..sort();
    return {
      'schemaVersion': currentSchemaVersion,
      'unlockedNodeIds': sortedNodes,
      'loadout': loadout.toJson(),
      'upgrades': {
        for (final entry in upgrades.entries) entry.key.name: entry.value,
      },
      'insignias': insignias,
      'totalRuns': totalRuns,
      'totalWins': totalWins,
      'bestRoom': bestRoom,
      'bestClearSeconds': bestClearSeconds,
      'sfxEnabled': sfxEnabled,
      'musicEnabled': musicEnabled,
      'hapticsEnabled': hapticsEnabled,
    };
  }

  factory MetaProgress.fromJson(Map<String, dynamic> json) {
    final rawUpgrades = json['upgrades'];
    if (rawUpgrades != null && rawUpgrades is! Map) {
      throw const FormatException('MetaProgress upgrades must be a map');
    }

    int readInt(String key, int fallback) {
      final value = json[key];
      return value is num ? value.toInt() : fallback;
    }

    bool readBool(String key, bool fallback) {
      final value = json[key];
      return value is bool ? value : fallback;
    }

    final rawSchema = json['schemaVersion'];
    final schemaVersion = rawSchema is num ? rawSchema.toInt() : 1;

    final rawBestClear = json['bestClearSeconds'];
    final parsedBestClear =
        rawBestClear is num && rawBestClear.isFinite && rawBestClear >= 0
        ? rawBestClear.toDouble()
        : null;

    var parsedInsignias = readInt('insignias', 0);

    // Lossless v1 -> v2 migration: refund all legacy Altar upgrades to Insignias.
    if (schemaVersion < currentSchemaVersion && rawUpgrades is Map) {
      for (final id in AltarUpgradeId.values) {
        final rawValue = rawUpgrades[id.name];
        if (rawValue is num) {
          parsedInsignias += id.refundForLevel(rawValue.toInt());
        }
      }
      return MetaProgress(
        schemaVersion: currentSchemaVersion,
        unlockedNodeIds: const {0},
        loadout: HeroLoadout.initial(),
        upgrades: const {},
        insignias: parsedInsignias,
        totalRuns: readInt('totalRuns', 0),
        totalWins: readInt('totalWins', 0),
        bestRoom: readInt('bestRoom', 0),
        bestClearSeconds: parsedBestClear,
        sfxEnabled: readBool('sfxEnabled', true),
        musicEnabled: readBool('musicEnabled', true),
        hapticsEnabled: readBool('hapticsEnabled', true),
      );
    }

    final rawNodes = json['unlockedNodeIds'];
    if (rawNodes != null && rawNodes is! List) {
      throw const FormatException('MetaProgress unlockedNodeIds must be a list');
    }
    final parsedNodes = <int>{0};
    if (rawNodes is List) {
      for (final entry in rawNodes) {
        if (entry is num) {
          final id = entry.toInt();
          if (id >= 0 && id < ConstellationTree.totalNodes) {
            parsedNodes.add(id);
          }
        }
      }
    }

    final rawLoadout = json['loadout'];
    final parsedLoadout = rawLoadout is Map<String, dynamic>
        ? HeroLoadout.fromJson(rawLoadout)
        : (rawLoadout is Map
              ? HeroLoadout.fromJson(Map<String, dynamic>.from(rawLoadout))
              : HeroLoadout.initial());

    return MetaProgress(
      schemaVersion: currentSchemaVersion,
      unlockedNodeIds: parsedNodes,
      loadout: parsedLoadout.sanitized(parsedNodes, ConstellationTree.instance),
      upgrades: const {},
      insignias: parsedInsignias,
      totalRuns: readInt('totalRuns', 0),
      totalWins: readInt('totalWins', 0),
      bestRoom: readInt('bestRoom', 0),
      bestClearSeconds: parsedBestClear,
      sfxEnabled: readBool('sfxEnabled', true),
      musicEnabled: readBool('musicEnabled', true),
      hapticsEnabled: readBool('hapticsEnabled', true),
    );
  }
}
