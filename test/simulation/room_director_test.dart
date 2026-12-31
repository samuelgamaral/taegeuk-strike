import 'dart:math';

import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/models/boon.dart';
import 'package:taegeuk_strike/models/run_state.dart';
import 'package:taegeuk_strike/simulation/arena_geometry.dart';
import 'package:taegeuk_strike/simulation/enemy_ai.dart';
import 'package:taegeuk_strike/simulation/room_director.dart';

bool _isStrictlyInsideSafeArena(EnemyInstance enemy, ArenaBounds arena) {
  final r = arena.playableRect;
  final insidePlayable =
      enemy.position.x >= r.left + enemy.radius &&
      enemy.position.x <= r.right - enemy.radius &&
      enemy.position.y >= r.top + enemy.radius &&
      enemy.position.y <= r.bottom - enemy.radius;
  if (!insidePlayable) return false;

  for (final obs in arena.obstacles) {
    final cx = enemy.position.x.clamp(obs.left, obs.right);
    final cy = enemy.position.y.clamp(obs.top, obs.bottom);
    final dx = enemy.position.x - cx;
    final dy = enemy.position.y - cy;
    if (dx * dx + dy * dy < enemy.radius * enemy.radius - 1e-4) {
      return false;
    }
  }
  return true;
}

RunState _runStateAt(int roomIndex, {List<EquippedBoon> boons = const []}) {
  return RunState(
    roomIndex: roomIndex,
    biome: RoomDirector.biomeForRoom(roomIndex),
    roomType: RoomDirector.roomTypeForRoom(roomIndex),
    hp: 100,
    maxHp: 100,
    revivesLeft: 0,
    seed: 42,
    boons: boons,
  );
}

void main() {
  group('biomeForRoom & roomTypeForRoom', () {
    test('maps rooms 1-9 to Acts 1-3 biomes', () {
      for (final room in [1, 2, 3]) {
        expect(RoomDirector.biomeForRoom(room), Biome.hanokCourtyard);
      }
      for (final room in [4, 5, 6]) {
        expect(RoomDirector.biomeForRoom(room), Biome.bambooForest);
      }
      for (final room in [7, 8, 9]) {
        expect(RoomDirector.biomeForRoom(room), Biome.mountainTemple);
      }
      expect(() => RoomDirector.biomeForRoom(0), throwsRangeError);
      expect(() => RoomDirector.biomeForRoom(10), throwsRangeError);
    });

    test('maps key rooms to exact encounter types', () {
      expect(RoomDirector.roomTypeForRoom(1), RoomType.combat);
      expect(RoomDirector.roomTypeForRoom(2), RoomType.combat);
      expect(RoomDirector.roomTypeForRoom(3), RoomType.miniBoss);
      expect(RoomDirector.roomTypeForRoom(4), RoomType.combat);
      expect(RoomDirector.roomTypeForRoom(5), RoomType.merchant);
      expect(RoomDirector.roomTypeForRoom(6), RoomType.elite);
      expect(RoomDirector.roomTypeForRoom(7), RoomType.combat);
      expect(RoomDirector.roomTypeForRoom(8), RoomType.sanctuary);
      expect(RoomDirector.roomTypeForRoom(9), RoomType.finalBoss);
    });
  });

  group('spawnEnemiesForRoom', () {
    test(
      'Room 3 spawns guardaRealLanca and Room 9 spawns graoMestreBaekho',
      () {
        final rng = Random(7);
        final miniArena = ArenaLayouts.forBiome(
          Biome.hanokCourtyard,
          isBossRoom: true,
        );
        final miniEnemies = RoomDirector.spawnEnemiesForRoom(
          3,
          RoomType.miniBoss,
          miniArena,
          rng,
        );
        expect(
          miniEnemies.any((e) => e.type == EnemyType.guardaRealLanca),
          isTrue,
        );

        final finalArena = ArenaLayouts.forBiome(
          Biome.mountainTemple,
          isBossRoom: true,
        );
        final finalEnemies = RoomDirector.spawnEnemiesForRoom(
          9,
          RoomType.finalBoss,
          finalArena,
          rng,
        );
        expect(
          finalEnemies.any((e) => e.type == EnemyType.graoMestreBaekho),
          isTrue,
        );
      },
    );

    test('every spawned enemy across all 9 rooms is strictly inside playableRect and clear of obstacles', () {
      final rng = Random(123);
      for (var room = 1; room <= 9; room++) {
        final biome = RoomDirector.biomeForRoom(room);
        final type = RoomDirector.roomTypeForRoom(room);
        final arena = ArenaLayouts.forBiome(
          biome,
          isBossRoom: type == RoomType.miniBoss || type == RoomType.finalBoss,
        );
        final enemies = RoomDirector.spawnEnemiesForRoom(
          room,
          type,
          arena,
          rng,
        );

        if (type == RoomType.merchant || type == RoomType.sanctuary) {
          expect(enemies, isEmpty);
          continue;
        }
        expect(enemies, isNotEmpty);
        for (final enemy in enemies) {
          expect(
            _isStrictlyInsideSafeArena(enemy, arena),
            isTrue,
            reason:
                'Enemy ${enemy.id} in room $room spawned at ${enemy.position}',
          );
        }
      }
    });

    test(
      'alternate Room 5 combat room spawns enemies and Dojang spawns dummy',
      () {
        final rng = Random(11);
        final bambooArena = ArenaLayouts.forBiome(Biome.bambooForest);
        final altRoom5 = RoomDirector.spawnEnemiesForRoom(
          5,
          RoomType.combat,
          bambooArena,
          rng,
        );
        expect(altRoom5, isNotEmpty);
        for (final enemy in altRoom5) {
          expect(_isStrictlyInsideSafeArena(enemy, bambooArena), isTrue);
        }

        final dojangArena = ArenaLayouts.forBiome(Biome.dojang);
        final dojangSpawns = RoomDirector.spawnEnemiesForRoom(
          0,
          RoomType.dojang,
          dojangArena,
          rng,
        );
        expect(dojangSpawns, hasLength(1));
        expect(dojangSpawns.first.type, EnemyType.bonecoTreino);
        expect(dojangSpawns.first.isDummy, isTrue);
        expect(
          _isStrictlyInsideSafeArena(dojangSpawns.first, dojangArena),
          isTrue,
        );
      },
    );
  });

  group('generateNextDoors', () {
    test('returns 2 valid doors for rooms 1-7 with explicit Trigrams and merchant choice after Room 4', () {
      final rng = Random(99);
      for (var room = 1; room <= 7; room++) {
        final state = _runStateAt(room);
        final doors = RoomDirector.generateNextDoors(room, state, rng);
        expect(
          doors,
          hasLength(2),
          reason: 'Expected 2 doors after room $room',
        );

        for (final door in doors) {
          if (door.rewardType == DoorRewardType.trigramBoon) {
            expect(door.trigram, isNotNull);
          }
          // Without owned boons, never emit a dead scrollUpgrade door.
          expect(door.rewardType, isNot(DoorRewardType.scrollUpgrade));
        }

        if (room == 4) {
          expect(doors.any((d) => d.nextRoomType == RoomType.merchant), isTrue);
          expect(doors.any((d) => d.nextRoomType == RoomType.combat), isTrue);
        }
      }
    });

    test('Room 8 offers exactly 1 Final Boss gate leading to Room 9', () {
      final rng = Random(5);
      final doors = RoomDirector.generateNextDoors(8, _runStateAt(8), rng);
      expect(doors, hasLength(1));
      expect(doors.single.nextRoomType, RoomType.finalBoss);
      expect(doors.single.rewardType, DoorRewardType.finalBoss);
    });

    test('Room 9 returns no next doors', () {
      final doors = RoomDirector.generateNextDoors(
        9,
        _runStateAt(9),
        Random(5),
      );
      expect(doors, isEmpty);
    });
  });

  group('generateShopStock', () {
    test('returns tea, scroll upgrade, trigram boon with explicit trigram, and insignia priced in Won', () {
      final stock = RoomDirector.generateShopStock(5, Random(17));
      final kinds = stock.map((s) => s.kind).toSet();

      expect(kinds, contains(ShopItemKind.healTea));
      expect(kinds, contains(ShopItemKind.scrollUpgrade));
      expect(kinds, contains(ShopItemKind.trigramBoon));
      expect(kinds, contains(ShopItemKind.insignia));
      for (final item in stock) {
        expect(item.priceWon, greaterThan(0));
        expect(item.purchased, isFalse);
        if (item.kind == ShopItemKind.trigramBoon) {
          expect(item.trigram, isNotNull);
        }
      }
    });
  });

  group('isRoomCleared (Review Focus #5)', () {
    test('stays false while Mini-Boss reinforcements or Baekho clones remain alive', () {
      final deadMiniBoss = EnemyInstance.create(
        id: 'mini',
        type: EnemyType.guardaRealLanca,
        position: Vector2(200, 200),
      )..hp = 0;
      final livingSummon = EnemyInstance.create(
        id: 'summon_1',
        type: EnemyType.recrutaSombrio,
        position: Vector2(240, 200),
        isSummon: true,
      );

      expect(
        RoomDirector.isRoomCleared([deadMiniBoss, livingSummon], false),
        isFalse,
      );
      livingSummon.hp = 0;
      expect(
        RoomDirector.isRoomCleared([deadMiniBoss, livingSummon], true),
        isFalse,
      );
      expect(
        RoomDirector.isRoomCleared([deadMiniBoss, livingSummon], false),
        isTrue,
      );

      final deadBaekho = EnemyInstance.create(
        id: 'baekho',
        type: EnemyType.graoMestreBaekho,
        position: Vector2(300, 220),
      )..hp = 0;
      final livingClone = EnemyInstance.create(
        id: 'clone_1',
        type: EnemyType.baekhoClone,
        position: Vector2(340, 220),
        isSummon: true,
      );

      expect(
        RoomDirector.isRoomCleared([deadBaekho, livingClone], false),
        isFalse,
      );
      livingClone.hp = 0;
      expect(
        RoomDirector.isRoomCleared([deadBaekho, livingClone], false),
        isTrue,
      );
    });

    test('ignores Dojang training dummy when checking room clear', () {
      final dummy = EnemyInstance.create(
        id: 'dummy',
        type: EnemyType.bonecoTreino,
        position: Vector2(300, 220),
      );
      final deadEnemy = EnemyInstance.create(
        id: 'e1',
        type: EnemyType.recrutaSombrio,
        position: Vector2(240, 220),
      )..hp = 0;

      expect(RoomDirector.isRoomCleared([dummy, deadEnemy], false), isTrue);
      expect(RoomDirector.isRoomCleared([dummy], true), isFalse);
    });
  });
}
