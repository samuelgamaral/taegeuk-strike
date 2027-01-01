import 'dart:math';

import 'package:flame/extensions.dart';

import '../core/constants.dart';
import '../models/boon.dart';
import '../models/run_state.dart';
import 'arena_geometry.dart';
import 'enemy_ai.dart';

/// Pure-Dart director driving the 3-Act, 9-room Korean roguelite progression,
/// safe arena enemy spawns, reward gates, merchant stock, and room-clear checks.
abstract final class RoomDirector {
  /// Maps room index `1..9` to its South Korean biome act.
  static Biome biomeForRoom(int roomIndex) {
    if (roomIndex < 1 || roomIndex > GameConstants.totalRooms) {
      throw RangeError.range(
        roomIndex,
        1,
        GameConstants.totalRooms,
        'roomIndex',
      );
    }
    if (roomIndex <= 3) return Biome.hanokCourtyard;
    if (roomIndex <= 6) return Biome.bambooForest;
    return Biome.mountainTemple;
  }

  /// Maps room index `1..9` to its default encounter [RoomType].
  static RoomType roomTypeForRoom(int roomIndex) {
    if (roomIndex < 1 || roomIndex > GameConstants.totalRooms) {
      throw RangeError.range(
        roomIndex,
        1,
        GameConstants.totalRooms,
        'roomIndex',
      );
    }
    return switch (roomIndex) {
      3 => RoomType.miniBoss,
      5 => RoomType.merchant,
      6 => RoomType.elite,
      8 => RoomType.sanctuary,
      9 => RoomType.finalBoss,
      _ => RoomType.combat,
    };
  }

  /// Spawns enemies (or the Dojang training dummy) strictly inside the safe
  /// interior of [arena.playableRect] and clear of all obstacles.
  static List<EnemyInstance> spawnEnemiesForRoom(
    int roomIndex,
    RoomType type,
    ArenaBounds arena,
    Random rng,
  ) {
    if (type == RoomType.merchant || type == RoomType.sanctuary) {
      return const [];
    }

    if (type == RoomType.dojang) {
      final pos = EnemyAIController.findSafeSpawnPosition(
        preferred: arena.center + Vector2(95.0, 0.0),
        radius: EnemyType.bonecoTreino.radius,
        arena: arena,
        avoidCenter: arena.center,
        avoidRadius: 48.0,
      );
      return [
        EnemyInstance.create(
          id: 'dojang_dummy',
          type: EnemyType.bonecoTreino,
          position: pos,
        ),
      ];
    }

    if (type == RoomType.miniBoss) {
      final pos = EnemyAIController.findSafeSpawnPosition(
        preferred: arena.center + Vector2(0.0, -56.0),
        radius: EnemyType.guardaRealLanca.radius,
        arena: arena,
      );
      return [
        EnemyInstance.create(
          id: 'r${roomIndex}_guarda_real',
          type: EnemyType.guardaRealLanca,
          position: pos,
          initialCooldown: 0.45,
        ),
      ];
    }

    if (type == RoomType.finalBoss) {
      final pos = EnemyAIController.findSafeSpawnPosition(
        preferred: arena.center + Vector2(0.0, -70.0),
        radius: EnemyType.graoMestreBaekho.radius,
        arena: arena,
      );
      return [
        EnemyInstance.create(
          id: 'r${roomIndex}_grao_mestre_baekho',
          type: EnemyType.graoMestreBaekho,
          position: pos,
          initialCooldown: 0.45,
        ),
      ];
    }

    final roster = _buildWaveRoster(roomIndex, type);
    final hpScale = _hpScaleForRoom(roomIndex, type);
    final enemies = <EnemyInstance>[];
    final occupied = <Vector2>[];
    final radii = <double>[];
    // Player enters near the lower center of combat rooms.
    final entryAvoid = Vector2(
      arena.center.x,
      arena.playableRect.bottom - 52.0,
    );

    final rect = arena.playableRect;
    for (var i = 0; i < roster.length; i++) {
      final enemyType = roster[i];
      final preferred = _pickSpreadAnchor(i, roster.length, rect, rng);
      final pos = EnemyAIController.findSafeSpawnPosition(
        preferred: preferred,
        radius: enemyType.radius,
        arena: arena,
        existingPositions: occupied,
        existingRadii: radii,
        avoidCenter: entryAvoid,
        avoidRadius: 56.0,
      );
      occupied.add(pos);
      radii.add(enemyType.radius);
      enemies.add(
        EnemyInstance.create(
          id: 'r${roomIndex}_${enemyType.name}_$i',
          type: enemyType,
          position: pos,
          hpScale: hpScale,
          isElite: type == RoomType.elite,
          initialCooldown: 0.30 + rng.nextDouble() * 0.45,
        ),
      );
    }

    return enemies;
  }

  /// Generates the next gate options shown when clearing [currentRoomIndex]:
  /// - Rooms `1..7`: 2 valid choices (Room 4 offers Room 5 merchant vs combat).
  /// - Room `8`: 1 Final Boss gate leading to Room 9.
  /// - Room `9+`: empty list (run victory).
  static List<DoorOption> generateNextDoors(
    int currentRoomIndex,
    RunState state,
    Random rng,
  ) {
    if (currentRoomIndex >= GameConstants.totalRooms) {
      return const [];
    }

    if (currentRoomIndex == 8) {
      return const [
        DoorOption(
          id: 0,
          nextRoomType: RoomType.finalBoss,
          rewardType: DoorRewardType.finalBoss,
        ),
      ];
    }

    final nextRoom = currentRoomIndex + 1;
    final hasBoons = state.boons.any((b) => b.level < BoonPoolService.maxLevel);
    final act = nextRoom <= 3 ? 1 : (nextRoom <= 6 ? 2 : 3);
    final wonReward = 55 + act * 15;
    final insigniaReward = 10 + act * 10;

    if (currentRoomIndex == 4) {
      final altOptions = <DoorRewardType>[
        DoorRewardType.trigramBoon,
        DoorRewardType.insignias,
        DoorRewardType.won,
        if (hasBoons) DoorRewardType.scrollUpgrade,
      ];
      final altReward = altOptions[rng.nextInt(altOptions.length)];
      return [
        const DoorOption(
          id: 0,
          nextRoomType: RoomType.merchant,
          rewardType: DoorRewardType.merchant,
        ),
        _buildDoorOption(
          id: 1,
          nextRoomType: RoomType.combat,
          rewardType: altReward,
          usedTrigrams: const {},
          wonReward: wonReward + 25,
          insigniaReward: insigniaReward + 6,
          rng: rng,
        ),
      ];
    }

    final nextRoomType = roomTypeForRoom(nextRoom);
    final candidateRewards = <DoorRewardType>[
      DoorRewardType.trigramBoon,
      DoorRewardType.ginsengTea,
      DoorRewardType.won,
      DoorRewardType.insignias,
      if (hasBoons) DoorRewardType.scrollUpgrade,
    ]..shuffle(rng);

    // Guarantee at least one Trigram gate after Room 1 to accelerate early builds.
    final firstReward = currentRoomIndex == 1
        ? DoorRewardType.trigramBoon
        : candidateRewards.first;
    final secondPool = candidateRewards.where((r) => r != firstReward).toList();
    final secondReward = secondPool.isEmpty
        ? DoorRewardType.trigramBoon
        : secondPool.first;

    final usedTrigrams = <Trigram>{};
    final door0 = _buildDoorOption(
      id: 0,
      nextRoomType: nextRoomType,
      rewardType: firstReward,
      usedTrigrams: usedTrigrams,
      wonReward: wonReward,
      insigniaReward: insigniaReward,
      rng: rng,
    );
    if (door0.trigram != null) usedTrigrams.add(door0.trigram!);

    final door1 = _buildDoorOption(
      id: 1,
      nextRoomType: nextRoomType,
      rewardType: secondReward,
      usedTrigrams: usedTrigrams,
      wonReward: wonReward,
      insigniaReward: insigniaReward,
      rng: rng,
    );

    return [door0, door1];
  }

  /// Generates merchant stock priced in *Won* for Room 5 (Tea House) and Room 8
  /// (Final Sanctuary & Merchant).
  static List<ShopItem> generateShopStock(int roomIndex, Random rng) {
    final actBonus = roomIndex >= 7 ? 20 : 0;
    final trigrams = List<Trigram>.from(Trigram.values)..shuffle(rng);
    final chosenTrigram = trigrams.first;

    return [
      ShopItem(
        id: 'shop_r${roomIndex}_heal_tea',
        kind: ShopItemKind.healTea,
        title: 'Chá de Cura',
        description: 'Restaura 40% da Vida imediatamente.',
        priceWon: 45 + actBonus,
      ),
      ShopItem(
        id: 'shop_r${roomIndex}_ginseng_tea',
        kind: ShopItemKind.ginsengTea,
        title: 'Chá de Ginseng',
        description: '+25 de Vida Máxima e cura imediata.',
        priceWon: 85 + actBonus,
      ),
      ShopItem(
        id: 'shop_r${roomIndex}_scroll',
        kind: ShopItemKind.scrollUpgrade,
        title: 'Pergaminho de Técnica',
        description: 'Evolui +1 nível de uma Bênção equipada.',
        priceWon: 95 + actBonus,
      ),
      ShopItem(
        id: 'shop_r${roomIndex}_trigram',
        kind: ShopItemKind.trigramBoon,
        title: 'Bênção de ${chosenTrigram.displayName}',
        description:
            '${chosenTrigram.symbol} Nova bênção do trigrama ${chosenTrigram.displayName}.',
        priceWon: 110 + actBonus,
        trigram: chosenTrigram,
      ),
      ShopItem(
        id: 'shop_r${roomIndex}_insignia',
        kind: ShopItemKind.insignia,
        title: 'Insígnia de Faixa',
        description:
            'Concede +${roomIndex >= 7 ? 40 : 25} Insígnias permanentes.',
        priceWon: 70 + actBonus,
      ),
    ];
  }

  /// Review Focus #5: returns `true` ONLY when [pendingReinforcements] is
  /// `false` AND every non-dummy enemy (including Mini-Boss reinforcements and
  /// Baekho Phase 2 clones) has `hp <= 0`.
  static bool isRoomCleared(
    List<EnemyInstance> enemies,
    bool pendingReinforcements,
  ) {
    if (pendingReinforcements) return false;
    for (final enemy in enemies) {
      if (enemy.isDummy) continue;
      if (enemy.hp > 0) return false;
    }
    return true;
  }

  static List<EnemyType> _buildWaveRoster(int roomIndex, RoomType type) {
    if (type == RoomType.elite) {
      return const [
        EnemyType.assassinoBambu,
        EnemyType.assassinoBambu,
        EnemyType.mongeEscudo,
        EnemyType.arqueiroEspiritual,
        EnemyType.arqueiroEspiritual,
      ];
    }

    return switch (roomIndex) {
      1 => const [
        EnemyType.recrutaSombrio,
        EnemyType.recrutaSombrio,
        EnemyType.recrutaSombrio,
      ],
      2 => const [
        EnemyType.recrutaSombrio,
        EnemyType.recrutaSombrio,
        EnemyType.arqueiroEspiritual,
        EnemyType.mongeEscudo,
      ],
      4 => const [
        EnemyType.recrutaSombrio,
        EnemyType.recrutaSombrio,
        EnemyType.assassinoBambu,
        EnemyType.arqueiroEspiritual,
      ],
      5 => const [
        EnemyType.assassinoBambu,
        EnemyType.assassinoBambu,
        EnemyType.mongeEscudo,
        EnemyType.arqueiroEspiritual,
      ],
      7 => const [
        EnemyType.mongeEscudo,
        EnemyType.mongeEscudo,
        EnemyType.assassinoBambu,
        EnemyType.assassinoBambu,
        EnemyType.arqueiroEspiritual,
        EnemyType.arqueiroEspiritual,
      ],
      _ => const [
        EnemyType.recrutaSombrio,
        EnemyType.arqueiroEspiritual,
        EnemyType.mongeEscudo,
      ],
    };
  }

  static double _hpScaleForRoom(int roomIndex, RoomType type) {
    if (type == RoomType.elite) return 1.25;
    if (roomIndex >= 7) return 1.35;
    if (roomIndex == 5) return 1.15;
    if (roomIndex >= 4) return 1.10;
    return 1.0;
  }

  static Vector2 _pickSpreadAnchor(
    int index,
    int total,
    Rect playableRect,
    Random rng,
  ) {
    final t = total <= 1 ? 0.5 : index / (total - 1);
    final padX = 56.0;
    final left = playableRect.left + padX;
    final right = playableRect.right - padX;
    final x = left + (right - left) * t + (rng.nextDouble() - 0.5) * 28.0;
    final topBand = playableRect.top + 48.0;
    final midBand = playableRect.top + playableRect.height * 0.56;
    final y = topBand + (midBand - topBand) * rng.nextDouble();
    return Vector2(x, y);
  }

  static DoorOption _buildDoorOption({
    required int id,
    required RoomType nextRoomType,
    required DoorRewardType rewardType,
    required Set<Trigram> usedTrigrams,
    required int wonReward,
    required int insigniaReward,
    required Random rng,
  }) {
    Trigram? trigram;
    var bonusAmount = 0;

    switch (rewardType) {
      case DoorRewardType.trigramBoon:
        final available = Trigram.values
            .where((t) => !usedTrigrams.contains(t))
            .toList(growable: false);
        final pool = available.isNotEmpty ? available : Trigram.values;
        trigram = pool[rng.nextInt(pool.length)];
      case DoorRewardType.ginsengTea:
        bonusAmount = 25;
      case DoorRewardType.won:
        bonusAmount = wonReward;
      case DoorRewardType.insignias:
        bonusAmount = insigniaReward;
      case DoorRewardType.scrollUpgrade:
      case DoorRewardType.merchant:
      case DoorRewardType.finalBoss:
        break;
    }

    return DoorOption(
      id: id,
      nextRoomType: nextRoomType,
      rewardType: rewardType,
      trigram: trigram,
      bonusAmount: bonusAmount,
    );
  }
}
