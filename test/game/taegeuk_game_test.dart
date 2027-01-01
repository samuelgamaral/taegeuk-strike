import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taegeuk_strike/audio/audio_service.dart';
import 'package:taegeuk_strike/game/components/arena_renderer.dart';
import 'package:taegeuk_strike/game/taegeuk_game.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/models/boon.dart';
import 'package:taegeuk_strike/models/constellation_catalog.dart';
import 'package:taegeuk_strike/models/constellation_tree.dart';
import 'package:taegeuk_strike/models/run_state.dart';
import 'package:taegeuk_strike/services/storage_service.dart';
import 'package:taegeuk_strike/simulation/arena_geometry.dart';
import 'package:taegeuk_strike/simulation/combat_engine.dart';
import 'package:taegeuk_strike/simulation/enemy_ai.dart';
import 'package:taegeuk_strike/simulation/room_director.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<StorageService> createStorage([
    Map<String, Object> seed = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(seed);
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  group('TaegeukGame.computeVisibleWorldSize (Review Focus #5)', () {
    test(
      'returns exact full-bleed 270px-tall dimensions for 16:9, 20:9, and 21:9',
      () {
        final size16x9 = TaegeukGame.computeVisibleWorldSize(
          Vector2(1920, 1080),
        );
        expect(size16x9.x, closeTo(480.0, 0.001));
        expect(size16x9.y, closeTo(270.0, 0.001));

        final size20x9 = TaegeukGame.computeVisibleWorldSize(
          Vector2(2400, 1080),
        );
        expect(size20x9.x, closeTo(600.0, 0.001));
        expect(size20x9.y, closeTo(270.0, 0.001));

        final size21x9 = TaegeukGame.computeVisibleWorldSize(
          Vector2(2520, 1080),
        );
        expect(size21x9.x, closeTo(630.0, 0.001));
        expect(size21x9.y, closeTo(270.0, 0.001));
      },
    );

    test('guards non-positive viewports and clamps extreme ultrawide inside 680x420', () {
      final fallback = TaegeukGame.computeVisibleWorldSize(Vector2.zero());
      expect(fallback.y, equals(270.0));
      expect(fallback.x, greaterThan(0.0));

      final extreme = TaegeukGame.computeVisibleWorldSize(Vector2(4000, 1080));
      expect(extreme.x, equals(680.0));
      expect(extreme.y, equals(270.0));
    });

    test(
      'every biome arena artwork covers the full 21:9 camera with zero void',
      () {
        final ultrawide = TaegeukGame.computeVisibleWorldSize(
          Vector2(2520, 1080),
        );
        for (final biome in Biome.values) {
          for (final isBoss in [false, true]) {
            final bounds = ArenaLayouts.forBiome(biome, isBossRoom: isBoss);
            expect(bounds.outerWidth, greaterThanOrEqualTo(680.0));
            expect(bounds.outerHeight, greaterThanOrEqualTo(420.0));
            expect(bounds.outerWidth, greaterThanOrEqualTo(ultrawide.x));
            expect(bounds.outerHeight, greaterThanOrEqualTo(ultrawide.y));
          }
        }
      },
    );
  });

  group('TaegeukGame lifecycle & room-boundary checkpoints', () {
    test(
      'initializes in Dojang with training dummy and title overlay in testMode',
      () async {
        final storage = await createStorage();
        final game = TaegeukGame(storage: storage, testMode: true, seed: 123);
        await game.onLoad();

        expect(game.inDojang, isTrue);
        expect(game.overlayNotifier.value, GameOverlayState.title);
        expect(game.enemies.length, 1);
        expect(game.enemies.first.isDummy, isTrue);
        expect(game.hudNotifier.value.inDojang, isTrue);
        expect(game.hudNotifier.value.hasSavedRun, isFalse);

        game.enterDojang();
        expect(game.overlayNotifier.value, GameOverlayState.playing);
        expect(game.inDojang, isTrue);
      },
    );

    test('closeOverlay restores previous overlay (Title->records->title, Dojang->records->playing)', () async {
      final storage = await createStorage();
      final game = TaegeukGame(storage: storage, testMode: true, seed: 123);
      await game.onLoad();
      expect(game.overlayNotifier.value, GameOverlayState.title);

      game.openOverlay(GameOverlayState.records);
      expect(game.overlayNotifier.value, GameOverlayState.records);
      game.closeOverlay();
      expect(game.overlayNotifier.value, GameOverlayState.title);

      game.enterDojang();
      game.openOverlay(GameOverlayState.records);
      game.closeOverlay();
      expect(game.overlayNotifier.value, GameOverlayState.playing);
    });

    test('startNewRun transitions to Room 1, saves checkpoint, and continueSavedRun restores it', () async {
      final storage = await createStorage();
      final game = TaegeukGame(storage: storage, testMode: true, seed: 42);
      await game.onLoad();

      game.startNewRun(seed: 42);
      await Future<void>.delayed(Duration.zero);

      expect(game.inDojang, isFalse);
      expect(game.overlayNotifier.value, GameOverlayState.playing);
      expect(game.activeRun, isNotNull);
      expect(game.activeRun!.roomIndex, 1);
      expect(game.activeRun!.biome, Biome.hanokCourtyard);
      expect(game.enemies.where((e) => !e.isDummy).isNotEmpty, isTrue);

      final saved = storage.loadActiveRun();
      expect(saved, isNotNull);
      expect(saved!.roomIndex, 1);
      expect(saved.seed, 42);

      // Pause flushes current checkpoint state cleanly.
      game.onAppPaused();
      await Future<void>.delayed(Duration.zero);
      expect(storage.loadActiveRun()?.roomIndex, 1);

      // New game instance restores the saved run cleanly.
      final game2 = TaegeukGame(storage: storage, testMode: true, seed: 99);
      await game2.onLoad();
      expect(game2.hudNotifier.value.hasSavedRun, isTrue);
      expect(game2.hudNotifier.value.savedRunRoomIndex, 1);

      final restored = game2.continueSavedRun();
      expect(restored, isTrue);
      expect(game2.inDojang, isFalse);
      expect(game2.activeRun!.roomIndex, 1);
      expect(game2.activeRun!.seed, 42);
      expect(game2.overlayNotifier.value, GameOverlayState.playing);
    });

    test('selectBoonOffer applies boon, clears pending trigram, and persists checkpoint', () async {
      final pendingRun = RunState(
        roomIndex: 2,
        biome: Biome.hanokCourtyard,
        roomType: RoomType.combat,
        hp: 80,
        maxHp: 100,
        revivesLeft: 0,
        won: 50,
        seed: 7,
        pendingBoonTrigram: Trigram.gam,
      );
      final storage = await createStorage();
      await storage.saveActiveRun(pendingRun);

      final game = TaegeukGame(storage: storage, testMode: true, seed: 7);
      await game.onLoad();
      expect(game.continueSavedRun(), isTrue);
      expect(game.overlayNotifier.value, GameOverlayState.boonPicker);
      expect(game.pendingBoonOffers.length, 3);

      final offer = game.pendingBoonOffers.first;
      game.selectBoonOffer(offer);
      await Future<void>.delayed(Duration.zero);

      expect(game.activeRun!.pendingBoonTrigram, isNull);
      expect(game.overlayNotifier.value, GameOverlayState.playing);
      expect(storage.loadActiveRun()!.pendingBoonTrigram, isNull);
      if (offer.kind != BoonOfferKind.goldFallback) {
        expect(game.activeRun!.boons.any((b) => b.id == offer.boonId), isTrue);
      } else {
        expect(game.activeRun!.won, 50 + offer.bonusWon);
      }
    });

    test('unlockConstellationNode, unlockConstellationPath, equipHeroClass, equipHeroRelic, and respecConstellation persist to storage', () async {
      final tree = ConstellationTree.instance;
      final classNodeId = tree.classNodeId(HeroClassId.mestreTaegeuk)!;
      final relic = ConstellationCatalog.relics.firstWhere(
        (r) => r.slot == GearSlot.headgear,
      );
      final relicNodeId = tree.relicNodeId(relic.id)!;

      final storage = await createStorage();
      await storage.saveMeta(
        MetaProgress(insignias: 500, unlockedNodeIds: {0, relicNodeId}),
      );

      final game = TaegeukGame(storage: storage, testMode: true, seed: 5);
      await game.onLoad();
      expect(game.meta.totalUnlockedNodes, 1);

      expect(game.unlockConstellationNode(1), isTrue);
      expect(game.unlockConstellationPath(classNodeId), isTrue);
      game.equipHeroClass(HeroClassId.mestreTaegeuk);
      game.equipHeroRelic(GearSlot.headgear, relic.id);
      await Future<void>.delayed(Duration.zero);

      expect(game.meta.loadout.activeClassId, HeroClassId.mestreTaegeuk);
      expect(game.meta.loadout.headgearId, relic.id);
      expect(game.hudNotifier.value.unlockedNodeCount, game.meta.totalUnlockedNodes);
      expect(storage.loadMeta().loadout.activeClassId, HeroClassId.mestreTaegeuk);
      expect(storage.loadMeta().loadout.headgearId, relic.id);

      final totalBeforeRespec =
          game.meta.insignias + game.meta.spentInsignias(tree: tree);
      game.respecConstellation();
      await Future<void>.delayed(Duration.zero);

      expect(game.meta.insignias, totalBeforeRespec);
      expect(game.meta.totalUnlockedNodes, 0);
      expect(game.meta.loadout.activeClassId, HeroClassId.aprendiz);
      expect(game.meta.loadout.headgearId, isNull);
    });

    test(
      'buyShopItem grants +25 Insignias in Room 5 and +40 in Room 8',
      () async {
        for (final (roomIndex, expectedGain) in [(5, 25), (8, 40)]) {
          final stock = RoomDirector.generateShopStock(roomIndex, Random(1));
          final insigniaItem = stock.firstWhere(
            (item) => item.kind == ShopItemKind.insignia,
          );
          expect(insigniaItem.description, contains('+$expectedGain'));

          final storage = await createStorage();
          await storage.saveActiveRun(
            RunState(
              roomIndex: roomIndex,
              biome: RoomDirector.biomeForRoom(roomIndex),
              roomType: RoomDirector.roomTypeForRoom(roomIndex),
              hp: 100,
              maxHp: 100,
              revivesLeft: 0,
              won: 250,
              shopItems: stock,
              roomCleared: true,
              seed: 9,
            ),
          );

          final game = TaegeukGame(storage: storage, testMode: true, seed: 9);
          await game.onLoad();
          expect(game.continueSavedRun(), isTrue);
          final before = game.meta.insignias;
          expect(game.buyShopItem(insigniaItem), isTrue);
          await Future<void>.delayed(Duration.zero);

          expect(game.meta.insignias, before + expectedGain);
          expect(storage.loadMeta().insignias, before + expectedGain);
        }
      },
    );

    test(
      'PixelAtlas reads absolute boss y coordinates from atlas_manifest.json',
      () async {
        final manifest = await File('assets/images/atlas_manifest.json')
            .readAsString();
        final recorder = PictureRecorder();
        Canvas(recorder);
        final dummyImg = recorder.endRecording().toImageSync(1, 1);

        final atlas = PixelAtlas.parse(
          heroImage: dummyImg,
          beltOverlayImage: dummyImg,
          enemiesImage: dummyImg,
          tilesAndPropsImage: dummyImg,
          manifestJson: manifest,
        );

        expect(atlas.enemyFrame('guarda_real', 'idle')!.srcRect.top, 160.0);
        expect(atlas.enemyFrame('baekho_p1', 'idle')!.srcRect.top, 208.0);
        expect(atlas.enemyFrame('baekho_p2', 'idle')!.srcRect.top, 256.0);
        dummyImg.dispose();
      },
    );

    test(
      'Ginseng Tea +25 Max HP is preserved when picking fonteDaMontanha (+15%)',
      () async {
        final storage = await createStorage();
        await storage.saveActiveRun(
          RunState(
            roomIndex: 2,
            biome: Biome.hanokCourtyard,
            roomType: RoomType.combat,
            hp: 125,
            maxHp: 125,
            ginsengBonusHp: 25,
            revivesLeft: 0,
            seed: 11,
            pendingBoonTrigram: Trigram.gam,
          ),
        );

        final game = TaegeukGame(storage: storage, testMode: true, seed: 11);
        await game.onLoad();
        expect(game.continueSavedRun(), isTrue);

        game.selectBoonOffer(
          const BoonOffer.newBoon(
            boonId: BoonId.fonteDaMontanha,
            rarity: BoonRarity.common,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        // Base 100 * 1.15 = 115, plus explicit ginsengBonusHp +25 = 140.
        expect(game.activeRun!.maxHp, 140);
        expect(game.activeRun!.hp, 140);
        expect(storage.loadActiveRun()!.maxHp, 140);
        expect(storage.loadActiveRun()!.hp, 140);
        expect(storage.loadActiveRun()!.ginsengBonusHp, 25);
      },
    );

    test('espiritoIndomavel revives twice to 40% HP, lethal hit ends run, and post-defeat onAppPaused does not re-save', () async {
      final reviveNodes = ConstellationTree.instance.nodes
          .where((n) => n.statModifiers.revives > 0)
          .take(2)
          .map((n) => n.id)
          .toSet();
      expect(reviveNodes.length, 2);

      final storage = await createStorage();
      await storage.saveMeta(
        MetaProgress(unlockedNodeIds: {0, ...reviveNodes}),
      );

      final game = TaegeukGame(storage: storage, testMode: true, seed: 15);
      await game.onLoad();
      game.startNewRun(seed: 15);
      await Future<void>.delayed(Duration.zero);
      expect(game.activeRun!.revivesLeft, 2);

      final attacker = game.enemies.first;
      for (final other in game.enemies.skip(1)) {
        other.hp = 0;
      }

      // Drive real enemy attacks until both revives trigger and third lethal hit ends run.
      var sawRevive1 = false;
      var sawRevive2 = false;
      for (var step = 0; step < 1200 && game.activeRun != null; step++) {
        attacker.position = game.playerPosition + Vector2(12, 0);
        attacker.attackCooldown = 0.0;
        game.update(0.04);
        final run = game.activeRun;
        if (run != null) {
          if (run.revivesLeft == 1 && !sawRevive1) {
            sawRevive1 = true;
            expect(run.hp, (run.maxHp * 0.40).round());
          } else if (run.revivesLeft == 0 && !sawRevive2) {
            sawRevive2 = true;
            expect(run.hp, (run.maxHp * 0.40).round());
          }
        }
      }
      await Future<void>.delayed(Duration.zero);

      expect(sawRevive1, isTrue);
      expect(sawRevive2, isTrue);
      expect(game.activeRun, isNull);
      expect(game.overlayNotifier.value, GameOverlayState.runSummary);
      expect(storage.loadActiveRun(), isNull);

      game.onAppPaused();
      await Future<void>.delayed(Duration.zero);
      expect(storage.loadActiveRun(), isNull);
    });

    test('multi-target Special triggers tornadoSolar splash once while burning kill triggers espiritoArdente', () async {
      final storage = await createStorage();
      await storage.saveActiveRun(
        RunState(
          roomIndex: 1,
          biome: Biome.hanokCourtyard,
          roomType: RoomType.combat,
          hp: 100,
          maxHp: 100,
          revivesLeft: 0,
          seed: 21,
          boons: const [
            EquippedBoon(id: BoonId.tornadoSolar, rarity: BoonRarity.common),
            EquippedBoon(id: BoonId.espiritoArdente, rarity: BoonRarity.common),
          ],
        ),
      );

      final game = TaegeukGame(storage: storage, testMode: true, seed: 21);
      await game.onLoad();
      expect(game.continueSavedRun(), isTrue);
      expect(game.enemies.length, greaterThanOrEqualTo(3));

      final p = game.playerPosition;
      final e0 = game.enemies[0];
      final e1 = game.enemies[1];
      final e2 = game.enemies[2];

      e0
        ..position = p + Vector2(20, 0)
        ..hp = 10
        ..maxHp = 100
        ..status.applyBurn(duration: 3.0, dps: 8.0);
      e1
        ..position = p + Vector2(40, 0)
        ..hp = 200
        ..maxHp = 200;
      // Outside direct Special reach (56 + 11 = 67) & outside e0 explosion (60),
      // yet inside tornadoSolar splash radius (72).
      e2
        ..position = p + Vector2(-68, 0)
        ..hp = 200
        ..maxHp = 200;

      game.pressSpecial();
      game.update(0.016);

      expect(e0.hp, 0);
      // e1 takes 1 Tornado Solar splash (12) + 24 Espírito Ardente explosion + 32 direct Special = 68.
      expect(e1.hp, 132);
      // e2 takes ONLY 1 Tornado Solar splash (12), not 24.
      expect(e2.hp, 188);
    });

    test('mid-room onAppPaused preserves room-boundary checkpoint, and sanctuaryHealed & pendingScrollUpgrade survive resume', () async {
      // 1. Anti-farm room-boundary checkpointing
      final storage = await createStorage();
      final game = TaegeukGame(storage: storage, testMode: true, seed: 33);
      await game.onLoad();
      game.startNewRun(seed: 33);
      await Future<void>.delayed(Duration.zero);

      final victim = game.enemies.first;
      victim
        ..position = game.playerPosition + Vector2(20, 0)
        ..hp = 1;
      game.pressKick();
      game.update(0.016);
      expect(victim.hp, 0);
      expect(game.activeRun!.won, greaterThan(0));
      expect(game.activeRun!.pendingInsignias, greaterThan(0));
      expect(game.activeRun!.roomCleared, isFalse);

      game.onAppPaused();
      await Future<void>.delayed(Duration.zero);
      expect(storage.loadActiveRun()!.won, 0);
      expect(storage.loadActiveRun()!.pendingInsignias, 0);

      // 2. Sanctuary heal cannot be double-claimed after save/resume
      final storageSanctuary = await createStorage();
      await storageSanctuary.saveActiveRun(
        RunState(
          roomIndex: 8,
          biome: Biome.mountainTemple,
          roomType: RoomType.sanctuary,
          hp: 50,
          maxHp: 100,
          revivesLeft: 0,
          won: 300,
          roomCleared: true,
          seed: 44,
        ),
      );
      final sGame1 = TaegeukGame(
        storage: storageSanctuary,
        testMode: true,
        seed: 44,
      );
      await sGame1.onLoad();
      expect(sGame1.continueSavedRun(), isTrue);
      // Walk to shrine (center + (78, -16))
      final shrinePos = sGame1.currentArena.center + Vector2(78, -16);
      sGame1.setMoveVector((shrinePos - sGame1.playerPosition).normalized());
      for (
        var i = 0;
        i < 60 && sGame1.hudNotifier.value.interactZone != DojangZone.sanctuary;
        i++
      ) {
        sGame1.update(0.04);
      }
      expect(sGame1.hudNotifier.value.interactZone, DojangZone.sanctuary);
      sGame1.pressInteract();
      await Future<void>.delayed(Duration.zero);
      expect(sGame1.activeRun!.hp, 80);
      expect(storageSanctuary.loadActiveRun()!.sanctuaryHealed, isTrue);

      final sGame2 = TaegeukGame(
        storage: storageSanctuary,
        testMode: true,
        seed: 44,
      );
      await sGame2.onLoad();
      expect(sGame2.continueSavedRun(), isTrue);
      sGame2.setMoveVector((shrinePos - sGame2.playerPosition).normalized());
      for (var i = 0; i < 60; i++) {
        sGame2.update(0.04);
      }
      expect(
        sGame2.hudNotifier.value.interactZone,
        isNot(DojangZone.sanctuary),
      );
      sGame2.pressInteract();
      expect(sGame2.activeRun!.hp, 80);

      // 3. Pending Scroll Upgrade survives merchant buy + save/resume
      final storageScroll = await createStorage();
      final stock = RoomDirector.generateShopStock(5, Random(1));
      final scrollItem = stock.firstWhere(
        (s) => s.kind == ShopItemKind.scrollUpgrade,
      );
      await storageScroll.saveActiveRun(
        RunState(
          roomIndex: 5,
          biome: Biome.bambooForest,
          roomType: RoomType.merchant,
          hp: 100,
          maxHp: 100,
          revivesLeft: 0,
          won: 300,
          boons: const [
            EquippedBoon(id: BoonId.chamaDoDragao, rarity: BoonRarity.common),
          ],
          shopItems: stock,
          roomCleared: true,
          seed: 55,
        ),
      );
      final mGame1 = TaegeukGame(
        storage: storageScroll,
        testMode: true,
        seed: 55,
      );
      await mGame1.onLoad();
      expect(mGame1.continueSavedRun(), isTrue);
      expect(mGame1.buyShopItem(scrollItem), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(mGame1.overlayNotifier.value, GameOverlayState.scrollUpgrade);
      expect(storageScroll.loadActiveRun()!.pendingScrollUpgrade, isTrue);

      final mGame2 = TaegeukGame(
        storage: storageScroll,
        testMode: true,
        seed: 55,
      );
      await mGame2.onLoad();
      expect(mGame2.continueSavedRun(), isTrue);
      expect(mGame2.overlayNotifier.value, GameOverlayState.scrollUpgrade);
      mGame2.upgradeBoonById(BoonId.chamaDoDragao);
      await Future<void>.delayed(Duration.zero);
      expect(mGame2.activeRun!.boons.first.level, 2);
      expect(storageScroll.loadActiveRun()!.pendingScrollUpgrade, isFalse);
    });

    test(
      'AudioService testMode safely no-ops across all audio and haptic calls',
      () async {
        final audio = AudioService(
          meta: MetaProgress.initial(),
          testMode: true,
        );
        await audio.init();
        for (final sfx in GameSfx.values) {
          audio.playSfx(sfx);
        }
        for (final kind in HapticKind.values) {
          audio.triggerHaptic(kind);
        }
        audio.startBgm();
        expect(audio.bgmPlaying, isFalse);
        audio.pauseBgm();
        audio.resumeBgm();
        audio.updateMeta(
          MetaProgress(
            sfxEnabled: false,
            musicEnabled: false,
            hapticsEnabled: false,
          ),
        );
        audio.stopBgm();
        audio.dispose();
      },
    );

    test(
      'bosses resist knockback more strongly than regular enemies',
      () async {
        final storageRegular = await createStorage();
        final regularGame = TaegeukGame(
          storage: storageRegular,
          testMode: true,
          seed: 70,
        );
        await regularGame.onLoad();
        regularGame.startNewRun(seed: 70);
        final regular = regularGame.enemies.first;
        for (final other in regularGame.enemies.skip(1)) {
          other.hp = 0;
        }
        final regularStart = regularGame.playerPosition + Vector2(20, 0);
        regular
          ..position = regularStart.clone()
          ..hp = 200
          ..maxHp = 200;
        regularGame.pressKick();
        regularGame.update(0.016);
        final regularDisplacement = regular.position.distanceTo(regularStart);

        final storageBoss = await createStorage();
        await storageBoss.saveActiveRun(
          RunState(
            roomIndex: 3,
            biome: Biome.hanokCourtyard,
            roomType: RoomType.miniBoss,
            hp: 100,
            maxHp: 100,
            revivesLeft: 0,
            seed: 70,
          ),
        );
        final bossGame = TaegeukGame(
          storage: storageBoss,
          testMode: true,
          seed: 70,
        );
        await bossGame.onLoad();
        expect(bossGame.continueSavedRun(), isTrue);
        final boss = bossGame.enemies.first;
        final bossStart = bossGame.playerPosition + Vector2(20, 0);
        boss.position = bossStart.clone();
        bossGame.pressKick();
        bossGame.update(0.016);
        final bossDisplacement = boss.position.distanceTo(bossStart);

        expect(regularDisplacement, greaterThan(0.0));
        expect(bossDisplacement, greaterThan(0.0));
        expect(bossDisplacement, lessThan(regularDisplacement));
      },
    );
  });

  group('TaegeukGame v2.0 - reconciliation, boonCelebration, and economy v2', () {
    test('Review Focus #3: continueSavedRun reconciles HP, revivesLeft, shield <= 80, and preserves ginsengBonusHp across respec/class swap', () async {
      final tree = ConstellationTree.instance;
      final ironId = tree.classNodeId(HeroClassId.guardiaoFerro)!;
      final storage = await createStorage();
      await storage.saveMeta(
        MetaProgress(
          insignias: 500,
          unlockedNodeIds: {0, ironId},
        ).equipClass(HeroClassId.guardiaoFerro, tree: tree),
      );
      await storage.saveActiveRun(
        RunState(
          roomIndex: 2,
          biome: Biome.hanokCourtyard,
          roomType: RoomType.combat,
          hp: 150,
          maxHp: 160, // guardiaoFerro 135 + ginseng 25
          ginsengBonusHp: 25,
          shield: 99, // exceeds global cap 80
          revivesLeft: 2, // exceeds aprendiz 0
          seed: 91,
        ),
      );

      final game = TaegeukGame(storage: storage, testMode: true, seed: 91);
      await game.onLoad();
      // Respec back to aprendiz (100 base HP, 0 revives) while a run is saved.
      game.respecConstellation();
      await Future<void>.delayed(Duration.zero);

      expect(game.continueSavedRun(), isTrue);
      final run = game.activeRun!;
      expect(run.ginsengBonusHp, 25);
      expect(run.maxHp, 125); // aprendiz 100 + ginseng 25
      expect(run.hp, 125); // clamped, not exceeding newMaxHp
      expect(run.revivesLeft, 0); // clamped down to aprendiz 0
      expect(run.shield, lessThanOrEqualTo(80));
      expect(run.shield, 80);

      // Re-unlock & switch back to guardiaoFerro and hurt HP: no free heal or free revives!
      final hurtRun = run.copyWith(hp: 60, revivesLeft: 0, shield: 10);
      await storage.saveActiveRun(hurtRun);
      game.enterDojang();
      expect(game.unlockConstellationPath(ironId), isTrue);
      game.equipHeroClass(HeroClassId.guardiaoFerro);
      expect(game.continueSavedRun(), isTrue);
      final resumed = game.activeRun!;
      expect(resumed.ginsengBonusHp, 25);
      final expectedMaxHp = CombatEngine.computeMaxHp(
        meta: game.meta,
        boons: resumed.boons,
        ginsengBonusHp: 25,
      );
      expect(resumed.maxHp, expectedMaxHp);
      expect(resumed.maxHp, greaterThanOrEqualTo(160));
      expect(resumed.hp, 60); // NO free heal
      expect(resumed.revivesLeft, 0); // NO free revives
    });

    test('selectBoonOffer populates hudNotifier.value.boonCelebration and clears after 1.6s', () async {
      final storage = await createStorage();
      await storage.saveActiveRun(
        RunState(
          roomIndex: 2,
          biome: Biome.hanokCourtyard,
          roomType: RoomType.combat,
          hp: 100,
          maxHp: 100,
          revivesLeft: 0,
          seed: 77,
          pendingBoonTrigram: Trigram.ri,
        ),
      );

      final game = TaegeukGame(storage: storage, testMode: true, seed: 77);
      await game.onLoad();
      expect(game.continueSavedRun(), isTrue);
      expect(game.hudNotifier.value.boonCelebration, isNull);

      game.selectBoonOffer(
        const BoonOffer.newBoon(
          boonId: BoonId.chamaDoDragao,
          rarity: BoonRarity.rare,
        ),
      );
      expect(game.hudNotifier.value.boonCelebration, isNotNull);
      expect(game.hudNotifier.value.boonCelebration!.title, 'Chama do Dragão');

      // Advance >1.6s in small steps so the celebration banner clears.
      for (var i = 0; i < 40; i++) {
        game.update(0.045);
      }
      expect(game.hudNotifier.value.boonCelebration, isNull);
    });

    test('v2 enemy kill insignia drops grant +2 common, +5 elite, +20 miniBoss, +45 finalBoss', () async {
      Future<int> killDropFor({
        required int roomIndex,
        required RoomType roomType,
        required EnemyType enemyType,
        bool isElite = false,
      }) async {
        final storage = await createStorage();
        await storage.saveActiveRun(
          RunState(
            roomIndex: roomIndex,
            biome: RoomDirector.biomeForRoom(roomIndex),
            roomType: roomType,
            hp: 100,
            maxHp: 100,
            revivesLeft: 0,
            seed: 55,
          ),
        );
        final game = TaegeukGame(storage: storage, testMode: true, seed: 55);
        await game.onLoad();
        expect(game.continueSavedRun(), isTrue);
        final target = game.enemies.first;
        // Replace target attributes using a one-shot melee hit by killing spawned enemy:
        game.killEnemyForTesting(
          EnemyInstance.create(
            id: 'test_${enemyType.name}_${isElite ? 'e' : 'n'}',
            type: enemyType,
            position: target.position,
            isElite: isElite,
          ),
        );
        return game.activeRun!.pendingInsignias;
      }

      expect(
        await killDropFor(
          roomIndex: 1,
          roomType: RoomType.combat,
          enemyType: EnemyType.recrutaSombrio,
        ),
        2,
      );
      expect(
        await killDropFor(
          roomIndex: 6,
          roomType: RoomType.elite,
          enemyType: EnemyType.assassinoBambu,
          isElite: true,
        ),
        5,
      );
      expect(
        await killDropFor(
          roomIndex: 3,
          roomType: RoomType.miniBoss,
          enemyType: EnemyType.guardaRealLanca,
        ),
        20,
      );
      expect(
        await killDropFor(
          roomIndex: 9,
          roomType: RoomType.finalBoss,
          enemyType: EnemyType.graoMestreBaekho,
        ),
        45,
      );
    });
  });
}
