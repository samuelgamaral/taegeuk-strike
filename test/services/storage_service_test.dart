import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/models/boon.dart';
import 'package:taegeuk_strike/models/run_state.dart';
import 'package:taegeuk_strike/services/storage_service.dart';

void main() {
  group('StorageService', () {
    test('round-trips MetaProgress cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);

      expect(storage.loadMeta().totalUpgradeRanks, 0);

      final meta = MetaProgress(
        unlockedNodeIds: {for (var i = 0; i <= 20; i++) i},
        insignias: 55,
        totalRuns: 4,
        totalWins: 1,
        bestRoom: 9,
        bestClearSeconds: 488.5,
        sfxEnabled: false,
        musicEnabled: true,
        hapticsEnabled: false,
      );
      await storage.saveMeta(meta);

      final loaded = storage.loadMeta();
      expect(loaded.schemaVersion, 2);
      expect(loaded.unlockedNodeIds, meta.unlockedNodeIds);
      expect(loaded.insignias, 55);
      expect(loaded.totalRuns, 4);
      expect(loaded.totalWins, 1);
      expect(loaded.bestRoom, 9);
      expect(loaded.bestClearSeconds, 488.5);
      expect(loaded.sfxEnabled, isFalse);
      expect(loaded.musicEnabled, isTrue);
      expect(loaded.hapticsEnabled, isFalse);
      expect(loaded.beltRank, BeltRank.green);
    });

    test('round-trips and clears RunState cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);

      expect(storage.loadActiveRun(), isNull);

      final run = RunState(
        roomIndex: 4,
        biome: Biome.bambooForest,
        roomType: RoomType.combat,
        hp: 82,
        maxHp: 115,
        shield: 15,
        revivesLeft: 1,
        furyGauge: 64.5,
        won: 120,
        pendingInsignias: 18,
        boons: const [
          EquippedBoon(
            id: BoonId.chamaDoDragao,
            rarity: BoonRarity.rare,
            level: 2,
          ),
          EquippedBoon(
            id: BoonId.muralhaDeJade,
            rarity: BoonRarity.common,
            level: 1,
          ),
        ],
        nextDoors: const [
          DoorOption(
            id: 0,
            nextRoomType: RoomType.merchant,
            rewardType: DoorRewardType.merchant,
          ),
          DoorOption(
            id: 1,
            nextRoomType: RoomType.combat,
            rewardType: DoorRewardType.trigramBoon,
            trigram: Trigram.gam,
          ),
        ],
        shopItems: const [
          ShopItem(
            id: 'tea_1',
            kind: ShopItemKind.healTea,
            title: 'Chá de Ginseng',
            description: 'Restaura 40 HP.',
            priceWon: 40,
            purchased: false,
          ),
        ],
        roomCleared: true,
        rewardClaimed: false,
        elapsedSeconds: 215.25,
        enemiesDefeated: 14,
        seed: 9001,
        pendingBoonTrigram: Trigram.ri,
      );

      await storage.saveActiveRun(run);
      final loaded = storage.loadActiveRun();
      expect(loaded, isNotNull);
      expect(loaded!.roomIndex, 4);
      expect(loaded.biome, Biome.bambooForest);
      expect(loaded.roomType, RoomType.combat);
      expect(loaded.hp, 82);
      expect(loaded.maxHp, 115);
      expect(loaded.shield, 15);
      expect(loaded.revivesLeft, 1);
      expect(loaded.furyGauge, 64.5);
      expect(loaded.won, 120);
      expect(loaded.pendingInsignias, 18);
      expect(loaded.boons.length, 2);
      expect(loaded.boons.first.id, BoonId.chamaDoDragao);
      expect(loaded.boons.first.rarity, BoonRarity.rare);
      expect(loaded.boons.first.level, 2);
      expect(loaded.nextDoors.length, 2);
      expect(loaded.nextDoors.last.trigram, Trigram.gam);
      expect(loaded.shopItems.single.id, 'tea_1');
      expect(loaded.roomCleared, isTrue);
      expect(loaded.rewardClaimed, isFalse);
      expect(loaded.elapsedSeconds, 215.25);
      expect(loaded.enemiesDefeated, 14);
      expect(loaded.seed, 9001);
      expect(loaded.pendingBoonTrigram, Trigram.ri);

      await storage.clearActiveRun();
      expect(storage.loadActiveRun(), isNull);
    });

    test('gracefully recovers from malformed JSON (Review Focus #4)', () async {
      SharedPreferences.setMockInitialValues({
        StorageService.metaKey: '{{{bad',
        StorageService.activeRunKey: '{{{bad',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);

      final meta = storage.loadMeta();
      expect(meta.totalUpgradeRanks, 0);
      expect(meta.insignias, 0);
      expect(meta.beltRank, BeltRank.white);
      expect(meta.sfxEnabled, isTrue);
      expect(meta.musicEnabled, isTrue);
      expect(meta.hapticsEnabled, isTrue);

      expect(storage.loadActiveRun(), isNull);
    });

    test(
      'falls back safely when JSON container fields have wrong types',
      () async {
        final validRun = RunState(
          roomIndex: 3,
          biome: Biome.hanokCourtyard,
          roomType: RoomType.miniBoss,
          hp: 70,
          maxHp: 100,
          revivesLeft: 1,
          seed: 42,
        ).toJson();

        for (final corruptEntry in <String, Object>{
          'boons': 'corrupt',
          'nextDoors': 123,
          'shopItems': <String, Object>{},
        }.entries) {
          final badRun = Map<String, dynamic>.from(validRun)
            ..[corruptEntry.key] = corruptEntry.value;
          SharedPreferences.setMockInitialValues({
            StorageService.activeRunKey: jsonEncode(badRun),
          });
          final prefs = await SharedPreferences.getInstance();
          final storage = StorageService(prefs);

          expect(
            () => RunState.fromJson(badRun),
            throwsFormatException,
            reason: 'RunState.fromJson should reject ${corruptEntry.key}',
          );
          expect(
            storage.loadActiveRun(),
            isNull,
            reason: 'loadActiveRun should return null for ${corruptEntry.key}',
          );
        }

        final badMeta =
            MetaProgress.initial().copyWith(insignias: 99, bestRoom: 8).toJson()
              ..['upgrades'] = 'corrupt';
        SharedPreferences.setMockInitialValues({
          StorageService.metaKey: jsonEncode(badMeta),
        });
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);

        expect(() => MetaProgress.fromJson(badMeta), throwsFormatException);
        final recoveredMeta = storage.loadMeta();
        expect(recoveredMeta.totalUpgradeRanks, 0);
        expect(recoveredMeta.insignias, 0);
        expect(recoveredMeta.bestRoom, 0);
        expect(recoveredMeta.beltRank, BeltRank.white);
      },
    );

    test('migrates v1 MetaProgress JSON losslessly to v2 with full Insignia refund', () async {
      final legacyV1 = {
        'upgrades': {
          'passoDuplo': 1, // 25
          'vitalidade': 2, // 20 + 45 = 65
          'potenciaDoChute': 1, // 25
        },
        'insignias': 12,
        'totalRuns': 7,
        'totalWins': 1,
        'bestRoom': 9,
        'bestClearSeconds': 420.5,
        'sfxEnabled': false,
        'musicEnabled': true,
        'hapticsEnabled': false,
      };
      SharedPreferences.setMockInitialValues({
        StorageService.metaKey: jsonEncode(legacyV1),
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);

      final migrated = storage.loadMeta();
      expect(migrated.schemaVersion, 2);
      expect(migrated.insignias, 127); // 12 + 25 + 65 + 25
      expect(migrated.unlockedNodeIds, {0});
      expect(migrated.beltRank, BeltRank.white);
      expect(migrated.totalRuns, 7);
      expect(migrated.totalWins, 1);
      expect(migrated.bestRoom, 9);
      expect(migrated.bestClearSeconds, 420.5);
      expect(migrated.sfxEnabled, isFalse);
      expect(migrated.musicEnabled, isTrue);
      expect(migrated.hapticsEnabled, isFalse);
    });

    test('RunState.ginsengBonusHp defaults to 0 on v1 saves and round-trips in v2', () {
      final legacyRun = RunState(
        roomIndex: 2,
        biome: Biome.hanokCourtyard,
        roomType: RoomType.combat,
        hp: 80,
        maxHp: 125,
        revivesLeft: 0,
        seed: 7,
      ).toJson()
        ..remove('ginsengBonusHp');
      expect(RunState.fromJson(legacyRun).ginsengBonusHp, 0);

      final v2Run = RunState(
        roomIndex: 2,
        biome: Biome.hanokCourtyard,
        roomType: RoomType.combat,
        hp: 100,
        maxHp: 150,
        revivesLeft: 1,
        seed: 7,
        ginsengBonusHp: 50,
      );
      expect(RunState.fromJson(v2Run.toJson()).ginsengBonusHp, 50);
    });
  });
}
