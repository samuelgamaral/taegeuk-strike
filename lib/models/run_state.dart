import '../core/constants.dart';
import 'boon.dart';

/// Playable hub and the 3 South Korean biome acts.
enum Biome {
  dojang(displayName: 'Dojang'),
  hanokCourtyard(displayName: 'Pátio Hanok'),
  bambooForest(displayName: 'Floresta de Bambu'),
  mountainTemple(displayName: 'Templo da Montanha');

  const Biome({required this.displayName});

  final String displayName;
}

/// Encounter type for a room in the Dojang or 9-room run.
enum RoomType {
  dojang(displayName: 'Dojang'),
  combat(displayName: 'Combate'),
  elite(displayName: 'Elite'),
  miniBoss(displayName: 'Mini-Chefe'),
  merchant(displayName: 'Botequim de Chá'),
  sanctuary(displayName: 'Santuário'),
  finalBoss(displayName: 'Chefe Final');

  const RoomType({required this.displayName});

  final String displayName;
}

/// Reward icon shown above a Korean gate after clearing a room.
enum DoorRewardType {
  trigramBoon(displayName: 'Bênção de Trigrama'),
  ginsengTea(displayName: 'Chá de Ginseng'),
  won(displayName: 'Moedas Won'),
  insignias(displayName: 'Insígnias de Faixa'),
  scrollUpgrade(displayName: 'Pergaminho de Técnica'),
  merchant(displayName: 'Botequim de Chá'),
  finalBoss(displayName: 'Grão-Mestre Baekho');

  const DoorRewardType({required this.displayName});

  final String displayName;
}

class DoorOption {
  const DoorOption({
    required this.id,
    required this.nextRoomType,
    required this.rewardType,
    this.trigram,
    this.bonusAmount = 0,
  });

  final int id;
  final RoomType nextRoomType;
  final DoorRewardType rewardType;
  final Trigram? trigram;
  final int bonusAmount;

  String get label {
    if (rewardType == DoorRewardType.trigramBoon && trigram != null) {
      return '${trigram!.symbol} ${trigram!.displayName}';
    }
    return rewardType.displayName;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nextRoomType': nextRoomType.name,
    'rewardType': rewardType.name,
    'trigram': trigram?.name,
    'bonusAmount': bonusAmount,
  };

  factory DoorOption.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawNextRoomType = json['nextRoomType'];
    final rawRewardType = json['rewardType'];
    if (rawId is! num ||
        rawNextRoomType is! String ||
        rawRewardType is! String) {
      throw const FormatException('DoorOption missing required fields');
    }
    final rawTrigram = json['trigram'];
    final rawBonus = json['bonusAmount'];
    return DoorOption(
      id: rawId.toInt(),
      nextRoomType: RoomType.values.byName(rawNextRoomType),
      rewardType: DoorRewardType.values.byName(rawRewardType),
      trigram: rawTrigram is String ? Trigram.values.byName(rawTrigram) : null,
      bonusAmount: rawBonus is num ? rawBonus.toInt() : 0,
    );
  }
}

enum ShopItemKind { healTea, ginsengTea, scrollUpgrade, trigramBoon, insignia }

class ShopItem {
  const ShopItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    required this.priceWon,
    this.trigram,
    this.purchased = false,
  });

  final String id;
  final ShopItemKind kind;
  final String title;
  final String description;
  final int priceWon;
  final Trigram? trigram;
  final bool purchased;

  ShopItem copyWith({bool? purchased}) {
    return ShopItem(
      id: id,
      kind: kind,
      title: title,
      description: description,
      priceWon: priceWon,
      trigram: trigram,
      purchased: purchased ?? this.purchased,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'description': description,
    'priceWon': priceWon,
    'trigram': trigram?.name,
    'purchased': purchased,
  };

  factory ShopItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawKind = json['kind'];
    final rawTitle = json['title'];
    final rawDescription = json['description'];
    final rawPrice = json['priceWon'];
    if (rawId is! String ||
        rawKind is! String ||
        rawTitle is! String ||
        rawDescription is! String ||
        rawPrice is! num) {
      throw const FormatException('ShopItem missing required fields');
    }
    final rawTrigram = json['trigram'];
    final rawPurchased = json['purchased'];
    return ShopItem(
      id: rawId,
      kind: ShopItemKind.values.byName(rawKind),
      title: rawTitle,
      description: rawDescription,
      priceWon: rawPrice.toInt(),
      trigram: rawTrigram is String ? Trigram.values.byName(rawTrigram) : null,
      purchased: rawPurchased is bool ? rawPurchased : false,
    );
  }
}

/// Serializable room-boundary snapshot persisted locally between rooms and app pauses.
class RunState {
  RunState({
    required this.roomIndex,
    required this.biome,
    required this.roomType,
    required this.hp,
    required this.maxHp,
    this.shield = 0,
    required this.revivesLeft,
    this.furyGauge = 0.0,
    this.won = 0,
    this.pendingInsignias = 0,
    List<EquippedBoon> boons = const [],
    List<DoorOption> nextDoors = const [],
    List<ShopItem> shopItems = const [],
    this.roomCleared = false,
    this.rewardClaimed = false,
    this.elapsedSeconds = 0.0,
    this.enemiesDefeated = 0,
    required this.seed,
    this.pendingBoonTrigram,
    this.sanctuaryHealed = false,
    this.pendingScrollUpgrade = false,
    int ginsengBonusHp = 0,
  }) : boons = List.unmodifiable(boons),
       nextDoors = List.unmodifiable(nextDoors),
       shopItems = List.unmodifiable(shopItems),
       ginsengBonusHp = ginsengBonusHp < 0 ? 0 : ginsengBonusHp;

  final int roomIndex;
  final Biome biome;
  final RoomType roomType;
  final int hp;
  final int maxHp;
  final int shield;
  final int revivesLeft;
  final double furyGauge;
  final int won;
  final int pendingInsignias;
  final List<EquippedBoon> boons;
  final List<DoorOption> nextDoors;
  final List<ShopItem> shopItems;
  final bool roomCleared;
  final bool rewardClaimed;
  final double elapsedSeconds;
  final int enemiesDefeated;
  final int seed;
  final Trigram? pendingBoonTrigram;
  final bool sanctuaryHealed;
  final bool pendingScrollUpgrade;
  final int ginsengBonusHp;

  int get actNumber => roomIndex <= 3 ? 1 : (roomIndex <= 6 ? 2 : 3);

  RunState copyWith({
    int? roomIndex,
    Biome? biome,
    RoomType? roomType,
    int? hp,
    int? maxHp,
    int? shield,
    int? revivesLeft,
    double? furyGauge,
    int? won,
    int? pendingInsignias,
    List<EquippedBoon>? boons,
    List<DoorOption>? nextDoors,
    List<ShopItem>? shopItems,
    bool? roomCleared,
    bool? rewardClaimed,
    double? elapsedSeconds,
    int? enemiesDefeated,
    int? seed,
    Trigram? pendingBoonTrigram,
    bool clearPendingBoonTrigram = false,
    bool? sanctuaryHealed,
    bool? pendingScrollUpgrade,
    int? ginsengBonusHp,
  }) {
    return RunState(
      roomIndex: roomIndex ?? this.roomIndex,
      biome: biome ?? this.biome,
      roomType: roomType ?? this.roomType,
      hp: hp ?? this.hp,
      maxHp: maxHp ?? this.maxHp,
      shield: shield ?? this.shield,
      revivesLeft: revivesLeft ?? this.revivesLeft,
      furyGauge: furyGauge ?? this.furyGauge,
      won: won ?? this.won,
      pendingInsignias: pendingInsignias ?? this.pendingInsignias,
      boons: boons ?? this.boons,
      nextDoors: nextDoors ?? this.nextDoors,
      shopItems: shopItems ?? this.shopItems,
      roomCleared: roomCleared ?? this.roomCleared,
      rewardClaimed: rewardClaimed ?? this.rewardClaimed,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      enemiesDefeated: enemiesDefeated ?? this.enemiesDefeated,
      seed: seed ?? this.seed,
      pendingBoonTrigram: clearPendingBoonTrigram
          ? null
          : (pendingBoonTrigram ?? this.pendingBoonTrigram),
      sanctuaryHealed: sanctuaryHealed ?? this.sanctuaryHealed,
      pendingScrollUpgrade: pendingScrollUpgrade ?? this.pendingScrollUpgrade,
      ginsengBonusHp: ginsengBonusHp ?? this.ginsengBonusHp,
    );
  }

  Map<String, dynamic> toJson() => {
    'roomIndex': roomIndex,
    'biome': biome.name,
    'roomType': roomType.name,
    'hp': hp,
    'maxHp': maxHp,
    'shield': shield,
    'revivesLeft': revivesLeft,
    'furyGauge': furyGauge,
    'won': won,
    'pendingInsignias': pendingInsignias,
    'boons': boons.map((b) => b.toJson()).toList(growable: false),
    'nextDoors': nextDoors.map((d) => d.toJson()).toList(growable: false),
    'shopItems': shopItems.map((s) => s.toJson()).toList(growable: false),
    'roomCleared': roomCleared,
    'rewardClaimed': rewardClaimed,
    'elapsedSeconds': elapsedSeconds,
    'enemiesDefeated': enemiesDefeated,
    'seed': seed,
    'pendingBoonTrigram': pendingBoonTrigram?.name,
    'sanctuaryHealed': sanctuaryHealed,
    'pendingScrollUpgrade': pendingScrollUpgrade,
    'ginsengBonusHp': ginsengBonusHp,
  };

  factory RunState.fromJson(Map<String, dynamic> json) {
    final rawRoomIndex = json['roomIndex'];
    final rawBiome = json['biome'];
    final rawRoomType = json['roomType'];
    final rawHp = json['hp'];
    final rawMaxHp = json['maxHp'];
    final rawRevives = json['revivesLeft'];
    final rawSeed = json['seed'];

    if (rawRoomIndex is! num ||
        rawBiome is! String ||
        rawRoomType is! String ||
        rawHp is! num ||
        rawMaxHp is! num ||
        rawRevives is! num ||
        rawSeed is! num) {
      throw const FormatException('RunState missing required fields');
    }

    final roomIndex = rawRoomIndex.toInt();
    final maxHp = rawMaxHp.toInt();
    if (roomIndex < 1 || roomIndex > GameConstants.totalRooms || maxHp <= 0) {
      throw const FormatException('RunState values out of range');
    }

    final rawBoons = json['boons'];
    if (rawBoons != null && rawBoons is! List) {
      throw const FormatException('RunState boons must be a list');
    }
    final boons = <EquippedBoon>[];
    if (rawBoons is List) {
      for (final item in rawBoons) {
        if (item is Map<String, dynamic>) {
          boons.add(EquippedBoon.fromJson(item));
        } else if (item is Map) {
          boons.add(EquippedBoon.fromJson(Map<String, dynamic>.from(item)));
        } else {
          throw const FormatException('Invalid boon entry in RunState');
        }
      }
    }

    final rawDoors = json['nextDoors'];
    if (rawDoors != null && rawDoors is! List) {
      throw const FormatException('RunState nextDoors must be a list');
    }
    final nextDoors = <DoorOption>[];
    if (rawDoors is List) {
      for (final item in rawDoors) {
        if (item is Map<String, dynamic>) {
          nextDoors.add(DoorOption.fromJson(item));
        } else if (item is Map) {
          nextDoors.add(DoorOption.fromJson(Map<String, dynamic>.from(item)));
        } else {
          throw const FormatException('Invalid door entry in RunState');
        }
      }
    }

    final rawShop = json['shopItems'];
    if (rawShop != null && rawShop is! List) {
      throw const FormatException('RunState shopItems must be a list');
    }
    final shopItems = <ShopItem>[];
    if (rawShop is List) {
      for (final item in rawShop) {
        if (item is Map<String, dynamic>) {
          shopItems.add(ShopItem.fromJson(item));
        } else if (item is Map) {
          shopItems.add(ShopItem.fromJson(Map<String, dynamic>.from(item)));
        } else {
          throw const FormatException('Invalid shop item entry in RunState');
        }
      }
    }

    final rawPendingTrigram = json['pendingBoonTrigram'];
    final rawShield = json['shield'];
    final rawFury = json['furyGauge'];
    final rawWon = json['won'];
    final rawInsignias = json['pendingInsignias'];
    final rawRoomCleared = json['roomCleared'];
    final rawRewardClaimed = json['rewardClaimed'];
    final rawElapsed = json['elapsedSeconds'];
    final rawDefeated = json['enemiesDefeated'];
    final rawSanctuaryHealed = json['sanctuaryHealed'];
    final rawPendingScroll = json['pendingScrollUpgrade'];
    final rawGinsengBonus = json['ginsengBonusHp'];

    return RunState(
      roomIndex: roomIndex,
      biome: Biome.values.byName(rawBiome),
      roomType: RoomType.values.byName(rawRoomType),
      hp: rawHp.toInt().clamp(0, maxHp),
      maxHp: maxHp,
      shield: rawShield is num ? rawShield.toInt().clamp(0, 999) : 0,
      revivesLeft: rawRevives.toInt().clamp(0, GameConstants.maxRevivesCap),
      furyGauge: rawFury is num && rawFury.isFinite
          ? rawFury.toDouble().clamp(0.0, 100.0)
          : 0.0,
      won: rawWon is num ? rawWon.toInt().clamp(0, 999999) : 0,
      pendingInsignias: rawInsignias is num
          ? rawInsignias.toInt().clamp(0, 999999)
          : 0,
      boons: boons,
      nextDoors: nextDoors,
      shopItems: shopItems,
      roomCleared: rawRoomCleared is bool ? rawRoomCleared : false,
      rewardClaimed: rawRewardClaimed is bool ? rawRewardClaimed : false,
      elapsedSeconds:
          rawElapsed is num && rawElapsed.isFinite && rawElapsed >= 0
          ? rawElapsed.toDouble()
          : 0.0,
      enemiesDefeated: rawDefeated is num
          ? rawDefeated.toInt().clamp(0, 999999)
          : 0,
      seed: rawSeed.toInt(),
      pendingBoonTrigram: rawPendingTrigram is String
          ? Trigram.values.byName(rawPendingTrigram)
          : null,
      sanctuaryHealed: rawSanctuaryHealed is bool ? rawSanctuaryHealed : false,
      pendingScrollUpgrade: rawPendingScroll is bool ? rawPendingScroll : false,
      ginsengBonusHp: rawGinsengBonus is num
          ? rawGinsengBonus.toInt().clamp(0, 9999)
          : 0,
    );
  }
}
