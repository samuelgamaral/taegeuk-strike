import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/models/boon.dart';

void main() {
  group('BoonCatalog structure', () {
    test('contains exactly 16 Boons, 4 per Trigram with required slot layout', () {
      expect(BoonCatalog.all.length, 16);
      expect(BoonId.values.length, 16);

      for (final trigram in Trigram.values) {
        final boons = BoonCatalog.byTrigram(trigram);
        expect(boons.length, 4, reason: '$trigram should have 4 boons');
        expect(boons.where((b) => b.slot == BoonSlot.kick).length, 1);
        expect(boons.where((b) => b.slot == BoonSlot.dash).length, 1);
        expect(
          boons
              .where((b) => b.slot == BoonSlot.special || b.slot == BoonSlot.ki)
              .length,
          1,
        );
        expect(boons.where((b) => b.slot == BoonSlot.passive).length, 1);
        for (final boon in boons) {
          expect(boon.name, isNotEmpty);
          expect(boon.description, isNotEmpty);
        }
      }
    });
  });

  group('BoonPoolService.rollOffers (Review Focus #3)', () {
    test('never offers espiritoArdente before a Burn source is owned', () {
      for (var seed = 0; seed < 25; seed++) {
        final offers = BoonPoolService.rollOffers(
          trigram: Trigram.ri,
          owned: const [],
          rng: Random(seed),
        );
        expect(offers.length, 3);
        expect(
          offers.map((o) => o.boonId),
          isNot(contains(BoonId.espiritoArdente)),
        );
        expect(
          offers.map((o) => o.boonId).toSet(),
          {
            BoonId.chamaDoDragao,
            BoonId.rastroIncandescente,
            BoonId.tornadoSolar,
          },
        );
      }
    });

    test('unlocks espiritoArdente once any Ri Burn source is owned', () {
      const burnSources = [
        BoonId.chamaDoDragao,
        BoonId.rastroIncandescente,
        BoonId.tornadoSolar,
      ];

      for (final source in burnSources) {
        final offers = BoonPoolService.rollOffers(
          trigram: Trigram.ri,
          owned: [
            EquippedBoon(id: source, rarity: BoonRarity.common, level: 1),
          ],
          rng: Random(7),
        );
        expect(offers.length, 3);
        expect(
          offers.map((o) => o.boonId),
          contains(BoonId.espiritoArdente),
        );
      }
    });

    test('always returns 3 valid offers when owning 2, 3, or all 4 Boons of one Trigram', () {
      final owned2 = [
        const EquippedBoon(
          id: BoonId.chuteRelampago,
          rarity: BoonRarity.common,
          level: 1,
        ),
        const EquippedBoon(
          id: BoonId.passoDoTrovao,
          rarity: BoonRarity.rare,
          level: 2,
        ),
      ];
      final offers2 = BoonPoolService.rollOffers(
        trigram: Trigram.geon,
        owned: owned2,
        rng: Random(11),
      );
      expect(offers2.length, 3);
      expect(
        offers2.where((o) => o.kind == BoonOfferKind.newBoon).length,
        2,
      );
      expect(
        offers2.where((o) => o.kind == BoonOfferKind.upgradeOwned).length,
        1,
      );

      final owned3 = [
        ...owned2,
        const EquippedBoon(
          id: BoonId.kihapTempestuoso,
          rarity: BoonRarity.common,
          level: 1,
        ),
      ];
      final offers3 = BoonPoolService.rollOffers(
        trigram: Trigram.geon,
        owned: owned3,
        rng: Random(12),
      );
      expect(offers3.length, 3);
      expect(
        offers3.where((o) => o.kind == BoonOfferKind.newBoon).length,
        1,
      );
      expect(
        offers3.where((o) => o.kind == BoonOfferKind.upgradeOwned).length,
        2,
      );

      final owned4 = [
        ...owned3,
        const EquippedBoon(
          id: BoonId.ventoCeleste,
          rarity: BoonRarity.epic,
          level: 1,
        ),
      ];
      final offers4 = BoonPoolService.rollOffers(
        trigram: Trigram.geon,
        owned: owned4,
        rng: Random(13),
      );
      expect(offers4.length, 3);
      expect(
        offers4.every((o) => o.kind == BoonOfferKind.upgradeOwned),
        isTrue,
      );

      final owned4Maxed = [
        for (final boon in owned4) boon.copyWith(level: BoonPoolService.maxLevel),
      ];
      final offersFallback = BoonPoolService.rollOffers(
        trigram: Trigram.geon,
        owned: owned4Maxed,
        rng: Random(14),
      );
      expect(offersFallback.length, 3);
      expect(
        offersFallback.every((o) => o.kind == BoonOfferKind.goldFallback),
        isTrue,
      );
      expect(offersFallback.every((o) => o.bonusWon == 60), isTrue);

      final applied = BoonPoolService.applyOffer(
        owned4Maxed,
        offersFallback.first,
      );
      expect(applied.bonusWon, 60);
      expect(applied.boons.length, 4);
    });
  });

  group('Slot replacement and upgrade rules', () {
    test('replacing an occupied slot preserves Pergaminho level and bumps rarity up to epic', () {
      const commonOwned = [
        EquippedBoon(
          id: BoonId.chamaDoDragao,
          rarity: BoonRarity.common,
          level: 3,
        ),
      ];
      BoonOffer? kickSwap;
      for (var seed = 0; seed < 50; seed++) {
        final commonOffers = BoonPoolService.rollOffers(
          trigram: Trigram.geon,
          owned: commonOwned,
          rng: Random(seed),
        );
        for (final offer in commonOffers) {
          if (offer.boonId == BoonId.chuteRelampago) {
            kickSwap = offer;
            break;
          }
        }
        if (kickSwap != null) break;
      }
      expect(kickSwap, isNotNull);
      expect(kickSwap!.kind, BoonOfferKind.replaceSlot);
      expect(kickSwap.replacedBoonId, BoonId.chamaDoDragao);
      expect(kickSwap.rarity, BoonRarity.rare);
      expect(kickSwap.level, 3);

      final afterCommonSwap = BoonPoolService.applyOffer(commonOwned, kickSwap);
      expect(afterCommonSwap.bonusWon, 0);
      expect(afterCommonSwap.boons.length, 1);
      expect(afterCommonSwap.boons.single.id, BoonId.chuteRelampago);
      expect(afterCommonSwap.boons.single.rarity, BoonRarity.rare);
      expect(afterCommonSwap.boons.single.level, 3);

      final rareSwapOffer = BoonOffer.replaceSlot(
        boonId: BoonId.mareGelida,
        replacedBoonId: BoonId.chuteRelampago,
        rarity: BoonRarity.epic,
        level: 3,
      );
      final afterRareSwap = BoonPoolService.applyOffer(
        afterCommonSwap.boons,
        rareSwapOffer,
      );
      expect(afterRareSwap.boons.single.id, BoonId.mareGelida);
      expect(afterRareSwap.boons.single.rarity, BoonRarity.epic);
      expect(afterRareSwap.boons.single.level, 3);

      final epicSwapOffer = BoonOffer.replaceSlot(
        boonId: BoonId.forcaDaRocha,
        replacedBoonId: BoonId.mareGelida,
        rarity: BoonRarity.epic,
        level: 3,
      );
      final afterEpicSwap = BoonPoolService.applyOffer(
        afterRareSwap.boons,
        epicSwapOffer,
      );
      expect(afterEpicSwap.boons.single.id, BoonId.forcaDaRocha);
      expect(afterEpicSwap.boons.single.rarity, BoonRarity.epic);
      expect(afterEpicSwap.boons.single.level, 3);
    });

    test('upgradeOwned increments level and preserves rarity', () {
      const owned = [
        EquippedBoon(
          id: BoonId.fonteDaMontanha,
          rarity: BoonRarity.rare,
          level: 2,
        ),
      ];
      const offer = BoonOffer.upgradeOwned(
        boonId: BoonId.fonteDaMontanha,
        rarity: BoonRarity.rare,
        level: 3,
      );
      final result = BoonPoolService.applyOffer(owned, offer);
      expect(result.bonusWon, 0);
      expect(result.boons.single.id, BoonId.fonteDaMontanha);
      expect(result.boons.single.rarity, BoonRarity.rare);
      expect(result.boons.single.level, 3);
    });
  });
}
