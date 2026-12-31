import 'dart:ui';

import '../core/constants.dart';

/// Mastery belt ranks earned automatically from total purchased Altar levels.
///
/// Mastery passives are intentionally distinct from Altar tracks (no overlap).
/// Higher ranks preserve previously unlocked belt bonuses, while Black Belt
/// upgrades crit chance from 10% to 20% and unlocks the golden dash aura.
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
    minTotalRanks: 1,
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
    minTotalRanks: 3,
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
    minTotalRanks: 5,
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
    minTotalRanks: 8,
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
    minTotalRanks: 11,
    moveSpeedBonus: 0.05,
    insigniaBonus: 0.10,
    furyGainBonus: 0.10,
    critChance: 0.20,
    hasGoldenDashAura: true,
    passiveDescription: '+20% de chance de Crítico (1,5x) e Aura Dourada no Dash.',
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

/// The 5 independent permanent upgrade tracks at the Dojang Altar (11 total levels).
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
}

/// Persistent Dojang progression, personal records, and audio/haptics preferences.
class MetaProgress {
  MetaProgress({
    Map<AltarUpgradeId, int> upgrades = const {},
    int insignias = 0,
    int totalRuns = 0,
    int totalWins = 0,
    int bestRoom = 0,
    this.bestClearSeconds,
    this.sfxEnabled = true,
    this.musicEnabled = true,
    this.hapticsEnabled = true,
  })  : upgrades = Map.unmodifiable({
          for (final id in AltarUpgradeId.values)
            id: (upgrades[id] ?? 0).clamp(0, id.maxLevel),
        }),
        insignias = insignias < 0 ? 0 : insignias,
        totalRuns = totalRuns < 0 ? 0 : totalRuns,
        totalWins = totalWins < 0 ? 0 : totalWins,
        bestRoom = bestRoom.clamp(0, GameConstants.totalRooms);

  factory MetaProgress.initial() => MetaProgress();

  final Map<AltarUpgradeId, int> upgrades;
  final int insignias;
  final int totalRuns;
  final int totalWins;
  final int bestRoom;
  final double? bestClearSeconds;
  final bool sfxEnabled;
  final bool musicEnabled;
  final bool hapticsEnabled;

  int levelOf(AltarUpgradeId id) => (upgrades[id] ?? 0).clamp(0, id.maxLevel);

  int get totalUpgradeRanks => upgrades.values.fold<int>(0, (a, b) => a + b);

  BeltRank get beltRank => BeltRank.fromTotalRanks(totalUpgradeRanks);

  /// Base Dash charges before in-run Boons (1 base + 1 from Passo Duplo, capped at 2).
  int get baseDashCharges =>
      (GameConstants.baseDashCharges + levelOf(AltarUpgradeId.passoDuplo))
          .clamp(1, 2);

  /// Bonus max HP granted by Vitalidade (0 / 15 / 30 / 45).
  int get bonusMaxHp => levelOf(AltarUpgradeId.vitalidade) * 15;

  /// Base damage multiplier granted by Potência do Chute (1.0 / 1.1 / 1.2 / 1.3).
  double get damageMultiplier =>
      1.0 + levelOf(AltarUpgradeId.potenciaDoChute) * 0.10;

  /// Max Ki charges (2 base + 1 at Fluxo de Ki I, capped at 3).
  int get maxKiCharges => (GameConstants.kiBaseCharges +
          (levelOf(AltarUpgradeId.fluxoDeKi) >= 1 ? 1 : 0))
      .clamp(GameConstants.kiBaseCharges, GameConstants.maxKiChargesCap);

  /// Ki recharge multiplier (1.0 normally, 0.8 at Fluxo de Ki II).
  double get kiCooldownMultiplier =>
      levelOf(AltarUpgradeId.fluxoDeKi) >= 2 ? 0.8 : 1.0;

  /// Revives per run restoring 40% HP (0 / 1 / 2).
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
    return copyWith(
      upgrades: nextUpgrades,
      insignias: insignias - cost,
    );
  }

  MetaProgress copyWith({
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
    return {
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
    final parsedUpgrades = <AltarUpgradeId, int>{};
    if (rawUpgrades is Map) {
      for (final id in AltarUpgradeId.values) {
        final rawValue = rawUpgrades[id.name];
        if (rawValue is num) {
          parsedUpgrades[id] = rawValue.toInt().clamp(0, id.maxLevel);
        }
      }
    }

    int readInt(String key, int fallback) {
      final value = json[key];
      return value is num ? value.toInt() : fallback;
    }

    bool readBool(String key, bool fallback) {
      final value = json[key];
      return value is bool ? value : fallback;
    }

    final rawBestClear = json['bestClearSeconds'];
    final parsedBestClear =
        rawBestClear is num && rawBestClear.isFinite && rawBestClear >= 0
            ? rawBestClear.toDouble()
            : null;

    return MetaProgress(
      upgrades: parsedUpgrades,
      insignias: readInt('insignias', 0),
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
