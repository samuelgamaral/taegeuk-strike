import 'dart:math';
import 'dart:ui';

import '../core/constants.dart';

/// The 4 Trigrams of the South Korean flag (Taegeukgi).
enum Trigram {
  geon(
    symbol: '☰',
    displayName: 'Geon',
    elementName: 'Céu / Trovão',
    color: GameConstants.imperialGold,
  ),
  ri(
    symbol: '☲',
    displayName: 'Ri',
    elementName: 'Fogo / Sol',
    color: GameConstants.taegeukCrimson,
  ),
  gam(
    symbol: '☵',
    displayName: 'Gam',
    elementName: 'Água / Gelo',
    color: GameConstants.royalBlue,
  ),
  gon(
    symbol: '☷',
    displayName: 'Gon',
    elementName: 'Terra / Montanha',
    color: GameConstants.dancheongJade,
  );

  const Trigram({
    required this.symbol,
    required this.displayName,
    required this.elementName,
    required this.color,
  });

  final String symbol;
  final String displayName;
  final String elementName;
  final Color color;
}

/// Exclusive active slots plus unlimited stackable passives.
enum BoonSlot {
  kick(displayName: 'Chute'),
  dash(displayName: 'Dash'),
  special(displayName: 'Especial'),
  ki(displayName: 'Ki'),
  passive(displayName: 'Passivo');

  const BoonSlot({required this.displayName});

  final String displayName;

  bool get isExclusive => this != BoonSlot.passive;
}

/// Rarity tiers for Boons; slot swaps bump rarity by +1 capped at [epic].
enum BoonRarity {
  common(
    displayName: 'Comum',
    multiplier: 1.0,
    color: GameConstants.dobokWhite,
  ),
  rare(
    displayName: 'Raro',
    multiplier: 1.25,
    color: GameConstants.royalBlue,
  ),
  epic(
    displayName: 'Épico',
    multiplier: 1.5,
    color: GameConstants.imperialGold,
  );

  const BoonRarity({
    required this.displayName,
    required this.multiplier,
    required this.color,
  });

  final String displayName;
  final double multiplier;
  final Color color;

  BoonRarity get bumped => switch (this) {
        BoonRarity.common => BoonRarity.rare,
        BoonRarity.rare => BoonRarity.epic,
        BoonRarity.epic => BoonRarity.epic,
      };
}

/// Identifiers for all 16 Boons across the 4 Trigrams.
enum BoonId {
  // Geon (Céu / Trovão)
  chuteRelampago,
  passoDoTrovao,
  kihapTempestuoso,
  ventoCeleste,
  // Ri (Fogo / Sol)
  chamaDoDragao,
  rastroIncandescente,
  tornadoSolar,
  espiritoArdente,
  // Gam (Água / Gelo)
  mareGelida,
  fluxoSereno,
  ondaDeLotus,
  fonteDaMontanha,
  // Gon (Terra / Montanha)
  forcaDaRocha,
  muralhaDeJade,
  terremotoNaeryo,
  posturaInabalavel,
}

class BoonDefinition {
  const BoonDefinition({
    required this.id,
    required this.trigram,
    required this.slot,
    required this.name,
    required this.description,
    this.requiresBurnSource = false,
  });

  final BoonId id;
  final Trigram trigram;
  final BoonSlot slot;
  final String name;
  final String description;
  final bool requiresBurnSource;
}

class EquippedBoon {
  const EquippedBoon({
    required this.id,
    required this.rarity,
    this.level = 1,
  });

  final BoonId id;
  final BoonRarity rarity;
  final int level;

  BoonDefinition get definition => BoonCatalog.byId(id);

  /// Rarity multiplier compounded with +15% scaling per Pergaminho level above 1.
  double get powerScale => rarity.multiplier * (1.0 + 0.15 * (level - 1));

  EquippedBoon copyWith({
    BoonRarity? rarity,
    int? level,
  }) {
    return EquippedBoon(
      id: id,
      rarity: rarity ?? this.rarity,
      level: level ?? this.level,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id.name,
        'rarity': rarity.name,
        'level': level,
      };

  factory EquippedBoon.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawRarity = json['rarity'];
    final rawLevel = json['level'];
    if (rawId is! String) {
      throw const FormatException('EquippedBoon missing valid id');
    }
    final id = BoonId.values.byName(rawId);
    final rarity = rawRarity is String
        ? BoonRarity.values.byName(rawRarity)
        : BoonRarity.common;
    final level =
        rawLevel is num ? rawLevel.toInt().clamp(1, BoonPoolService.maxLevel) : 1;
    return EquippedBoon(id: id, rarity: rarity, level: level);
  }
}

enum BoonOfferKind {
  newBoon,
  replaceSlot,
  upgradeOwned,
  goldFallback,
}

class BoonOffer {
  const BoonOffer._({
    required this.kind,
    this.boonId,
    this.replacedBoonId,
    this.rarity,
    this.level = 1,
    this.bonusWon = 0,
  });

  const BoonOffer.newBoon({
    required BoonId boonId,
    required BoonRarity rarity,
    int level = 1,
  }) : this._(
          kind: BoonOfferKind.newBoon,
          boonId: boonId,
          rarity: rarity,
          level: level,
        );

  const BoonOffer.replaceSlot({
    required BoonId boonId,
    required BoonId replacedBoonId,
    required BoonRarity rarity,
    required int level,
  }) : this._(
          kind: BoonOfferKind.replaceSlot,
          boonId: boonId,
          replacedBoonId: replacedBoonId,
          rarity: rarity,
          level: level,
        );

  const BoonOffer.upgradeOwned({
    required BoonId boonId,
    required BoonRarity rarity,
    required int level,
  }) : this._(
          kind: BoonOfferKind.upgradeOwned,
          boonId: boonId,
          rarity: rarity,
          level: level,
        );

  const BoonOffer.goldFallback({
    int bonusWon = GameConstants.goldFallbackWon,
  }) : this._(
          kind: BoonOfferKind.goldFallback,
          bonusWon: bonusWon,
        );

  final BoonOfferKind kind;
  final BoonId? boonId;
  final BoonId? replacedBoonId;
  final BoonRarity? rarity;
  final int level;
  final int bonusWon;

  BoonDefinition? get definition =>
      boonId != null ? BoonCatalog.byId(boonId!) : null;

  BoonDefinition? get replacedDefinition =>
      replacedBoonId != null ? BoonCatalog.byId(replacedBoonId!) : null;
}

/// Complete catalog of the 16 Trigram Boons defined in spec §5.5.
abstract final class BoonCatalog {
  static const List<BoonDefinition> all = [
    // ☰ Geon (Céu / Trovão)
    BoonDefinition(
      id: BoonId.chuteRelampago,
      trigram: Trigram.geon,
      slot: BoonSlot.kick,
      name: 'Chute Relâmpago',
      description: 'Chutes disparam raios em cadeia em inimigos próximos.',
    ),
    BoonDefinition(
      id: BoonId.passoDoTrovao,
      trigram: Trigram.geon,
      slot: BoonSlot.dash,
      name: 'Passo do Trovão',
      description: 'Dash deixa um raio no ponto de partida.',
    ),
    BoonDefinition(
      id: BoonId.kihapTempestuoso,
      trigram: Trigram.geon,
      slot: BoonSlot.ki,
      name: 'Kihap Tempestuoso',
      description: 'Onda de Ki ricocheteia em +2 alvos.',
    ),
    BoonDefinition(
      id: BoonId.ventoCeleste,
      trigram: Trigram.geon,
      slot: BoonSlot.passive,
      name: 'Vento Celeste',
      description: '+1 carga de Dash (até máx. 3) e +15% vel. de movimento.',
    ),

    // ☲ Ri (Fogo / Sol)
    BoonDefinition(
      id: BoonId.chamaDoDragao,
      trigram: Trigram.ri,
      slot: BoonSlot.kick,
      name: 'Chama do Dragão',
      description: 'Chutes aplicam Queimadura (dano ao longo do tempo).',
    ),
    BoonDefinition(
      id: BoonId.rastroIncandescente,
      trigram: Trigram.ri,
      slot: BoonSlot.dash,
      name: 'Rastro Incandescente',
      description: 'Dash deixa brasas no chão que queimam perseguidores.',
    ),
    BoonDefinition(
      id: BoonId.tornadoSolar,
      trigram: Trigram.ri,
      slot: BoonSlot.special,
      name: 'Tornado Solar',
      description: 'Explosão de fogo em área que aplica Queimadura.',
    ),
    BoonDefinition(
      id: BoonId.espiritoArdente,
      trigram: Trigram.ri,
      slot: BoonSlot.passive,
      name: 'Espírito Ardente',
      description: 'Inimigos queimando explodem ao morrer.',
      requiresBurnSource: true,
    ),

    // ☵ Gam (Água / Gelo)
    BoonDefinition(
      id: BoonId.mareGelida,
      trigram: Trigram.gam,
      slot: BoonSlot.kick,
      name: 'Maré Gélida',
      description: 'Chutes aplicam Frio (-30% velocidade/ataque).',
    ),
    BoonDefinition(
      id: BoonId.fluxoSereno,
      trigram: Trigram.gam,
      slot: BoonSlot.dash,
      name: 'Fluxo Sereno',
      description:
          'Rastro gélido + Esquiva Perfeita cura 8 HP e congela atacante.',
    ),
    BoonDefinition(
      id: BoonId.ondaDeLotus,
      trigram: Trigram.gam,
      slot: BoonSlot.ki,
      name: 'Onda de Lótus',
      description: 'Ki explode em anel congelante em área.',
    ),
    BoonDefinition(
      id: BoonId.fonteDaMontanha,
      trigram: Trigram.gam,
      slot: BoonSlot.passive,
      name: 'Fonte da Montanha',
      description: 'Cura 12 HP ao limpar cada sala e +15% Vida Máxima.',
    ),

    // ☷ Gon (Terra / Montanha)
    BoonDefinition(
      id: BoonId.forcaDaRocha,
      trigram: Trigram.gon,
      slot: BoonSlot.kick,
      name: 'Força da Rocha',
      description: '+35% empurrão e +30 de dano extra em Wall-Slam.',
    ),
    BoonDefinition(
      id: BoonId.muralhaDeJade,
      trigram: Trigram.gon,
      slot: BoonSlot.dash,
      name: 'Muralha de Jade',
      description: 'Dash concede escudo de 15 HP (máx. 20, recarregado por sala).',
    ),
    BoonDefinition(
      id: BoonId.terremotoNaeryo,
      trigram: Trigram.gon,
      slot: BoonSlot.special,
      name: 'Terremoto Naeryo',
      description: 'Atordoa inimigos por 1,0s e amplia o raio.',
    ),
    BoonDefinition(
      id: BoonId.posturaInabalavel,
      trigram: Trigram.gon,
      slot: BoonSlot.passive,
      name: 'Postura Inabalável',
      description:
          '+30% de dano em alvos marcados/atordoados/frios e -15% dano sofrido.',
    ),
  ];

  static const Set<BoonId> burnSourceIds = {
    BoonId.chamaDoDragao,
    BoonId.rastroIncandescente,
    BoonId.tornadoSolar,
  };

  static final Map<BoonId, BoonDefinition> _byId = {
    for (final def in all) def.id: def,
  };

  static BoonDefinition byId(BoonId id) => _byId[id]!;

  static List<BoonDefinition> byTrigram(Trigram trigram) =>
      all.where((def) => def.trigram == trigram).toList(growable: false);

  static bool hasBurnSource(List<EquippedBoon> owned) =>
      owned.any((boon) => burnSourceIds.contains(boon.id));
}

/// Generates 3-card Trigram Boon choices with zero dead cards or soft-locks.
abstract final class BoonPoolService {
  static const int maxLevel = GameConstants.maxBoonLevel;

  static BoonRarity rollRarity(Random rng) {
    final roll = rng.nextDouble();
    if (roll < 0.10) return BoonRarity.epic;
    if (roll < 0.40) return BoonRarity.rare;
    return BoonRarity.common;
  }

  static List<BoonOffer> rollOffers({
    required Trigram trigram,
    required List<EquippedBoon> owned,
    required Random rng,
  }) {
    final ownedById = {for (final boon in owned) boon.id: boon};
    final hasBurn = BoonCatalog.hasBurnSource(owned);
    final pool = BoonCatalog.byTrigram(trigram);

    // Step 1: Unowned & eligible Boons from the requested Trigram.
    final eligibleNew = pool.where((def) {
      if (ownedById.containsKey(def.id)) return false;
      if (def.requiresBurnSource && !hasBurn) return false;
      return true;
    }).toList();
    eligibleNew.shuffle(rng);

    final offers = <BoonOffer>[];
    for (final def in eligibleNew) {
      if (offers.length >= GameConstants.boonOfferCount) break;
      final existingInSlot = _findInExclusiveSlot(owned, def.slot);
      if (existingInSlot != null) {
        offers.add(
          BoonOffer.replaceSlot(
            boonId: def.id,
            replacedBoonId: existingInSlot.id,
            rarity: existingInSlot.rarity.bumped,
            level: existingInSlot.level,
          ),
        );
      } else {
        offers.add(
          BoonOffer.newBoon(
            boonId: def.id,
            rarity: rollRarity(rng),
          ),
        );
      }
    }

    // Step 2: Fill remaining slots with +1 level upgrades of owned Boons from this Trigram.
    if (offers.length < GameConstants.boonOfferCount) {
      final upgradable = pool
          .map((def) => ownedById[def.id])
          .whereType<EquippedBoon>()
          .where((boon) => boon.level < maxLevel)
          .toList();
      upgradable.shuffle(rng);

      for (final boon in upgradable) {
        if (offers.length >= GameConstants.boonOfferCount) break;
        offers.add(
          BoonOffer.upgradeOwned(
            boonId: boon.id,
            rarity: boon.rarity,
            level: boon.level + 1,
          ),
        );
      }
    }

    // Step 3: Fill any remaining slots with +60 Won fallback cards.
    while (offers.length < GameConstants.boonOfferCount) {
      offers.add(const BoonOffer.goldFallback());
    }

    return offers;
  }

  /// Applies a chosen [offer] to [owned], returning the updated boon list and any Won gained.
  static ({List<EquippedBoon> boons, int bonusWon}) applyOffer(
    List<EquippedBoon> owned,
    BoonOffer offer,
  ) {
    final next = List<EquippedBoon>.from(owned);

    switch (offer.kind) {
      case BoonOfferKind.goldFallback:
        return (boons: next, bonusWon: offer.bonusWon);

      case BoonOfferKind.newBoon:
        final id = offer.boonId;
        if (id == null) return (boons: next, bonusWon: 0);
        final existingIdx = next.indexWhere((b) => b.id == id);
        if (existingIdx >= 0) {
          return (boons: next, bonusWon: 0);
        }
        next.add(
          EquippedBoon(
            id: id,
            rarity: offer.rarity ?? BoonRarity.common,
            level: offer.level.clamp(1, maxLevel),
          ),
        );
        return (boons: next, bonusWon: 0);

      case BoonOfferKind.replaceSlot:
        final id = offer.boonId;
        if (id == null) return (boons: next, bonusWon: 0);
        final slot = BoonCatalog.byId(id).slot;
        final replaceIdx = offer.replacedBoonId != null
            ? next.indexWhere((b) => b.id == offer.replacedBoonId)
            : next.indexWhere((b) => b.definition.slot == slot);
        if (replaceIdx >= 0) {
          final previous = next.removeAt(replaceIdx);
          next.add(
            EquippedBoon(
              id: id,
              rarity: previous.rarity.bumped,
              level: previous.level.clamp(1, maxLevel),
            ),
          );
        } else {
          next.add(
            EquippedBoon(
              id: id,
              rarity: offer.rarity ?? BoonRarity.common,
              level: offer.level.clamp(1, maxLevel),
            ),
          );
        }
        return (boons: next, bonusWon: 0);

      case BoonOfferKind.upgradeOwned:
        final id = offer.boonId;
        if (id == null) return (boons: next, bonusWon: 0);
        final existingIdx = next.indexWhere((b) => b.id == id);
        if (existingIdx >= 0) {
          final existing = next[existingIdx];
          next[existingIdx] = existing.copyWith(
            level: (existing.level + 1).clamp(1, maxLevel),
          );
        }
        return (boons: next, bonusWon: 0);
    }
  }

  static EquippedBoon? _findInExclusiveSlot(
    List<EquippedBoon> owned,
    BoonSlot slot,
  ) {
    if (!slot.isExclusive) return null;
    for (final boon in owned) {
      if (boon.definition.slot == slot) {
        return boon;
      }
    }
    return null;
  }
}
