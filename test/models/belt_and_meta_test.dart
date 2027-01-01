import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/core/constants.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';

void main() {
  group('BeltRank thresholds and non-overlapping mastery passives', () {
    test('maps total unlocked Constellation nodes 0/5/20/50/120/250 to the 6 Belts', () {
      expect(BeltRank.fromTotalRanks(0), BeltRank.white);
      expect(BeltRank.fromTotalRanks(4), BeltRank.white);
      expect(BeltRank.fromTotalRanks(5), BeltRank.yellow);
      expect(BeltRank.fromTotalRanks(19), BeltRank.yellow);
      expect(BeltRank.fromTotalRanks(20), BeltRank.green);
      expect(BeltRank.fromTotalRanks(49), BeltRank.green);
      expect(BeltRank.fromTotalRanks(50), BeltRank.blue);
      expect(BeltRank.fromTotalRanks(119), BeltRank.blue);
      expect(BeltRank.fromTotalRanks(120), BeltRank.red);
      expect(BeltRank.fromTotalRanks(249), BeltRank.red);
      expect(BeltRank.fromTotalRanks(250), BeltRank.black);
      expect(BeltRank.fromTotalRanks(999), BeltRank.black);
    });

    test(
      'each Belt milestone uses exact spec thresholds, colors, and passives',
      () {
        expect(BeltRank.white.minTotalRanks, 0);
        expect(BeltRank.white.displayName, 'Faixa Branca');
        expect(BeltRank.white.beltColor, GameConstants.dobokWhite);
        expect(BeltRank.white.moveSpeedBonus, 0.0);
        expect(BeltRank.white.insigniaBonus, 0.0);
        expect(BeltRank.white.furyGainBonus, 0.0);
        expect(BeltRank.white.critChance, 0.0);
        expect(BeltRank.white.hasGoldenDashAura, isFalse);

        expect(BeltRank.yellow.minTotalRanks, 5);
        expect(BeltRank.yellow.displayName, 'Faixa Amarela');
        expect(BeltRank.yellow.beltColor, GameConstants.imperialGold);
        expect(BeltRank.yellow.moveSpeedBonus, 0.05);
        expect(BeltRank.yellow.insigniaBonus, 0.0);
        expect(BeltRank.yellow.furyGainBonus, 0.0);
        expect(BeltRank.yellow.critChance, 0.0);
        expect(BeltRank.yellow.hasGoldenDashAura, isFalse);

        expect(BeltRank.green.minTotalRanks, 20);
        expect(BeltRank.green.displayName, 'Faixa Verde');
        expect(BeltRank.green.beltColor, GameConstants.dancheongJade);
        expect(BeltRank.green.moveSpeedBonus, 0.05);
        expect(BeltRank.green.insigniaBonus, 0.10);
        expect(BeltRank.green.furyGainBonus, 0.0);
        expect(BeltRank.green.critChance, 0.0);
        expect(BeltRank.green.hasGoldenDashAura, isFalse);

        expect(BeltRank.blue.minTotalRanks, 50);
        expect(BeltRank.blue.displayName, 'Faixa Azul');
        expect(BeltRank.blue.beltColor, GameConstants.royalBlue);
        expect(BeltRank.blue.moveSpeedBonus, 0.05);
        expect(BeltRank.blue.insigniaBonus, 0.10);
        expect(BeltRank.blue.furyGainBonus, 0.10);
        expect(BeltRank.blue.critChance, 0.0);
        expect(BeltRank.blue.hasGoldenDashAura, isFalse);

        expect(BeltRank.red.minTotalRanks, 120);
        expect(BeltRank.red.displayName, 'Faixa Vermelha');
        expect(BeltRank.red.beltColor, GameConstants.taegeukCrimson);
        expect(BeltRank.red.moveSpeedBonus, 0.05);
        expect(BeltRank.red.insigniaBonus, 0.10);
        expect(BeltRank.red.furyGainBonus, 0.10);
        expect(BeltRank.red.critChance, 0.10);
        expect(BeltRank.red.hasGoldenDashAura, isFalse);

        expect(BeltRank.black.minTotalRanks, 250);
        expect(BeltRank.black.displayName, 'Faixa Preta');
        expect(BeltRank.black.beltColor, GameConstants.inkBlack);
        expect(BeltRank.black.moveSpeedBonus, 0.05);
        expect(BeltRank.black.insigniaBonus, 0.10);
        expect(BeltRank.black.furyGainBonus, 0.10);
        expect(BeltRank.black.critChance, 0.20);
        expect(BeltRank.black.hasGoldenDashAura, isTrue);
      },
    );
  });

  group('Altar tracks and MetaProgress caps', () {
    test('has exactly 5 Altar tracks totaling 11 levels with valid costs', () {
      expect(AltarUpgradeId.values.length, 5);
      final totalMaxLevels = AltarUpgradeId.values.fold<int>(
        0,
        (sum, id) => sum + id.maxLevel,
      );
      expect(totalMaxLevels, 11);
      for (final id in AltarUpgradeId.values) {
        expect(id.costs.length, id.maxLevel);
        expect(id.title, isNotEmpty);
        expect(id.description, isNotEmpty);
      }
      expect(AltarUpgradeId.passoDuplo.maxLevel, 1);
      expect(AltarUpgradeId.vitalidade.maxLevel, 3);
      expect(AltarUpgradeId.potenciaDoChute.maxLevel, 3);
      expect(AltarUpgradeId.fluxoDeKi.maxLevel, 2);
      expect(AltarUpgradeId.espiritoIndomavel.maxLevel, 2);
    });

    test(
      'enforces legacy Altar shim caps while MetaProgress v2 tracks Constellation nodes',
      () {
        final initial = MetaProgress.initial();
        expect(initial.totalUpgradeRanks, 0);
        expect(initial.beltRank, BeltRank.white);
        expect(initial.baseDashCharges, 1);
        expect(initial.bonusMaxHp, 0);
        expect(initial.damageMultiplier, 1.0);
        expect(initial.maxKiCharges, 2);
        expect(initial.kiCooldownMultiplier, 1.0);
        expect(initial.revivesPerRun, 0);

        final maxed = MetaProgress(
          unlockedNodeIds: {for (var i = 0; i <= 250; i++) i},
          upgrades: {
            AltarUpgradeId.passoDuplo: 9,
            AltarUpgradeId.vitalidade: 9,
            AltarUpgradeId.potenciaDoChute: 9,
            AltarUpgradeId.fluxoDeKi: 9,
            AltarUpgradeId.espiritoIndomavel: 9,
          },
        );
        expect(maxed.totalUnlockedNodes, 250);
        expect(maxed.beltRank, BeltRank.black);
        expect(maxed.baseDashCharges, lessThanOrEqualTo(3));
        expect(maxed.bonusMaxHp, 45);
        expect(maxed.damageMultiplier, closeTo(1.3, 1e-9));
        expect(maxed.maxKiCharges, lessThanOrEqualTo(5));
        expect(maxed.kiCooldownMultiplier, 0.8);
        expect(maxed.revivesPerRun, lessThanOrEqualTo(3));
      },
    );

    test(
      'fluxoDeKi level 1 grants +1 Ki charge and level 2 adds -20% Ki CD',
      () {
        final level1 = MetaProgress(
          upgrades: const {AltarUpgradeId.fluxoDeKi: 1},
        );
        expect(level1.maxKiCharges, 3);
        expect(level1.kiCooldownMultiplier, 1.0);

        final level2 = MetaProgress(
          upgrades: const {AltarUpgradeId.fluxoDeKi: 2},
        );
        expect(level2.maxKiCharges, 3);
        expect(level2.kiCooldownMultiplier, 0.8);
      },
    );

    test('buyUpgrade deducts insignias and unlockNode promotes belt at v2 thresholds', () {
      final broke = MetaProgress.initial();
      expect(broke.canBuy(AltarUpgradeId.passoDuplo), isFalse);
      expect(broke.buyUpgrade(AltarUpgradeId.passoDuplo).totalUpgradeRanks, 0);

      final rich = MetaProgress.initial().copyWith(insignias: 100);
      final costPasso = AltarUpgradeId.passoDuplo.costs[0];
      expect(rich.canBuy(AltarUpgradeId.passoDuplo), isTrue);

      final afterFirst = rich.buyUpgrade(AltarUpgradeId.passoDuplo);
      expect(afterFirst.insignias, 100 - costPasso);
      expect(afterFirst.baseDashCharges, 2);
      expect(afterFirst.canBuy(AltarUpgradeId.passoDuplo), isFalse);

      final promoted = MetaProgress(
        unlockedNodeIds: const {0, 1, 2, 3, 4, 5},
      );
      expect(promoted.beltRank, BeltRank.yellow);
    });

    test('toJson / fromJson round-trips all v2 fields accurately', () {
      final original = MetaProgress(
        unlockedNodeIds: {for (var i = 0; i <= 50; i++) i},
        insignias: 42,
        totalRuns: 7,
        totalWins: 2,
        bestRoom: 9,
        bestClearSeconds: 512.75,
        sfxEnabled: true,
        musicEnabled: false,
        hapticsEnabled: true,
      );

      final decoded = MetaProgress.fromJson(original.toJson());
      expect(decoded.schemaVersion, 2);
      expect(decoded.unlockedNodeIds, original.unlockedNodeIds);
      expect(decoded.insignias, 42);
      expect(decoded.totalRuns, 7);
      expect(decoded.totalWins, 2);
      expect(decoded.bestRoom, 9);
      expect(decoded.bestClearSeconds, 512.75);
      expect(decoded.sfxEnabled, isTrue);
      expect(decoded.musicEnabled, isFalse);
      expect(decoded.hapticsEnabled, isTrue);
      expect(decoded.beltRank, BeltRank.blue);
    });
  });

  group('GameConstants spec palette and timings', () {
    test(
      'matches spec palette hex values and core camera/simulation constants',
      () {
        expect(GameConstants.dobokWhite.toARGB32(), 0xFFF7F5EE);
        expect(GameConstants.taegeukCrimson.toARGB32(), 0xFFCD2E3A);
        expect(GameConstants.royalBlue.toARGB32(), 0xFF0047A0);
        expect(GameConstants.inkBlack.toARGB32(), 0xFF141824);
        expect(GameConstants.imperialGold.toARGB32(), 0xFFF2B705);
        expect(GameConstants.dancheongJade.toARGB32(), 0xFF1E8A6E);

        expect(GameConstants.logicalHeight, 270.0);
        expect(GameConstants.minArenaWidth, 680.0);
        expect(GameConstants.minArenaHeight, 420.0);
        expect(GameConstants.maxDt, 0.05);
        expect(GameConstants.critMultiplier, 1.5);
        expect(GameConstants.wallSlamBaseBonus, 15);
      },
    );
  });
}
