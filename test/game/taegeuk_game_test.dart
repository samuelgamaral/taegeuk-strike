import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taegeuk_strike/game/components/arena_renderer.dart';
import 'package:taegeuk_strike/game/taegeuk_game.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/models/boon.dart';
import 'package:taegeuk_strike/models/run_state.dart';
import 'package:taegeuk_strike/services/storage_service.dart';
import 'package:taegeuk_strike/simulation/arena_geometry.dart';
import 'package:taegeuk_strike/simulation/room_director.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<StorageService> createStorage([Map<String, Object> seed = const {}]) async {
    SharedPreferences.setMockInitialValues(seed);
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  group('TaegeukGame.computeVisibleWorldSize (Review Focus #5)', () {
    test('returns exact full-bleed 270px-tall dimensions for 16:9, 20:9, and 21:9', () {
      final size16x9 = TaegeukGame.computeVisibleWorldSize(Vector2(1920, 1080));
      expect(size16x9.x, closeTo(480.0, 0.001));
      expect(size16x9.y, closeTo(270.0, 0.001));

      final size20x9 = TaegeukGame.computeVisibleWorldSize(Vector2(2400, 1080));
      expect(size20x9.x, closeTo(600.0, 0.001));
      expect(size20x9.y, closeTo(270.0, 0.001));

      final size21x9 = TaegeukGame.computeVisibleWorldSize(Vector2(2520, 1080));
      expect(size21x9.x, closeTo(630.0, 0.001));
      expect(size21x9.y, closeTo(270.0, 0.001));
    });

    test('guards non-positive viewports and clamps extreme ultrawide inside 680x420', () {
      final fallback = TaegeukGame.computeVisibleWorldSize(Vector2.zero());
      expect(fallback.y, equals(270.0));
      expect(fallback.x, greaterThan(0.0));

      final extreme = TaegeukGame.computeVisibleWorldSize(Vector2(4000, 1080));
      expect(extreme.x, equals(680.0));
      expect(extreme.y, equals(270.0));
    });

    test('every biome arena artwork covers the full 21:9 camera with zero void', () {
      final ultrawide = TaegeukGame.computeVisibleWorldSize(Vector2(2520, 1080));
      for (final biome in Biome.values) {
        for (final isBoss in [false, true]) {
          final bounds = ArenaLayouts.forBiome(biome, isBossRoom: isBoss);
          expect(bounds.outerWidth, greaterThanOrEqualTo(680.0));
          expect(bounds.outerHeight, greaterThanOrEqualTo(420.0));
          expect(bounds.outerWidth, greaterThanOrEqualTo(ultrawide.x));
          expect(bounds.outerHeight, greaterThanOrEqualTo(ultrawide.y));
        }
      }
    });
  });

  group('TaegeukGame lifecycle & room-boundary checkpoints', () {
    test('initializes in Dojang with training dummy and title overlay in testMode', () async {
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

    test('buyAltarUpgrade spends insignias, promotes belt rank, and updates storage', () async {
      final storage = await createStorage();
      await storage.saveMeta(MetaProgress(insignias: 60));

      final game = TaegeukGame(storage: storage, testMode: true, seed: 5);
      await game.onLoad();
      expect(game.meta.beltRank, BeltRank.white);

      final bought = game.buyAltarUpgrade(AltarUpgradeId.passoDuplo);
      await Future<void>.delayed(Duration.zero);

      expect(bought, isTrue);
      expect(game.meta.insignias, 35);
      expect(game.meta.beltRank, BeltRank.yellow);
      expect(storage.loadMeta().beltRank, BeltRank.yellow);
      expect(game.hudNotifier.value.beltRank, BeltRank.yellow);
      expect(game.hudNotifier.value.maxDashCharges, 2);
    });

    test('buyShopItem grants +12 Insignias in Room 5 and +18 in Room 8', () async {
      for (final (roomIndex, expectedGain) in [(5, 12), (8, 18)]) {
        final stock = RoomDirector.generateShopStock(roomIndex, Random(1));
        final insigniaItem =
            stock.firstWhere((item) => item.kind == ShopItemKind.insignia);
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
    });

    test('PixelAtlas reads absolute boss y coordinates from atlas_manifest.json', () async {
      final manifest = await File('assets/images/atlas_manifest.json').readAsString();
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
    });
  });
}
