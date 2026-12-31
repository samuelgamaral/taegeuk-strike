import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../models/boon.dart';
import 'hud_overlay.dart' show taegeukAccentColor;

/// 3-card Hades-style Trigram Boon picker styled with Korean lacquer cards.
class BoonModal extends StatelessWidget {
  const BoonModal({
    super.key,
    required this.offers,
    this.trigram,
    required this.onSelect,
  });

  final List<BoonOffer> offers;
  final Trigram? trigram;
  final ValueChanged<BoonOffer> onSelect;

  @override
  Widget build(BuildContext context) {
    final activeTrigram =
        trigram ??
        offers
            .where((o) => o.definition != null)
            .firstOrNull
            ?.definition
            ?.trigram;
    final headerColor = activeTrigram != null
        ? taegeukAccentColor(activeTrigram.color)
        : GameConstants.imperialGold;

    return ColoredBox(
      color: const Color(0xBA0C1018),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (activeTrigram != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: GameConstants.uiLacquer,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: headerColor, width: 1.8),
                          ),
                          child: Text(
                            activeTrigram.symbol,
                            style: TextStyle(
                              color: headerColor,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              activeTrigram != null
                                  ? 'Bênção de ${activeTrigram.displayName}'
                                  : 'Bênção de Trigrama',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: GameConstants.dobokWhite,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                            if (activeTrigram != null)
                              Text(
                                '${activeTrigram.elementName} · Escolha 1 técnica',
                                style: TextStyle(
                                  color: headerColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < offers.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _BoonOfferCard(
                            key: Key('boon_card_$i'),
                            offer: offers[i],
                            onTap: () => onSelect(offers[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 3-card *Pergaminho de Técnica* upgrade picker for already owned Boons.
class ScrollUpgradeModal extends StatelessWidget {
  const ScrollUpgradeModal({
    super.key,
    required this.ownedBoons,
    required this.onSelectBoon,
    this.onClose,
  });

  final List<EquippedBoon> ownedBoons;
  final ValueChanged<BoonId> onSelectBoon;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final upgradable = ownedBoons
        .where((b) => b.level < GameConstants.maxBoonLevel)
        .take(3)
        .toList(growable: false);

    return ColoredBox(
      color: const Color(0xBA0C1018),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.auto_stories_rounded,
                        color: GameConstants.imperialGold,
                        size: 22,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Pergaminho de Técnica',
                        style: TextStyle(
                          color: GameConstants.dobokWhite,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Aprimore uma bênção em +1 Nível (+15% de potência)',
                    style: TextStyle(
                      color: GameConstants.imperialGold,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (upgradable.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: GameConstants.uiLacquer,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: GameConstants.imperialGold,
                          width: 1.8,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Todas as suas bênçãos já estão no nível máximo.',
                            style: TextStyle(
                              color: GameConstants.dobokWhite,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (onClose != null) ...[
                            const SizedBox(height: 10),
                            ElevatedButton(
                              onPressed: onClose,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: GameConstants.taegeukCrimson,
                                foregroundColor: GameConstants.dobokWhite,
                              ),
                              child: const Text('Continuar'),
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < upgradable.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: _BoonOfferCard(
                              key: Key('scroll_card_$i'),
                              offer: BoonOffer.upgradeOwned(
                                boonId: upgradable[i].id,
                                rarity: upgradable[i].rarity,
                                level: upgradable[i].level + 1,
                              ),
                              onTap: () => onSelectBoon(upgradable[i].id),
                            ),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BoonOfferCard extends StatelessWidget {
  const _BoonOfferCard({super.key, required this.offer, required this.onTap});

  final BoonOffer offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isGold = offer.kind == BoonOfferKind.goldFallback;
    final def = offer.definition;
    final replaced = offer.replacedDefinition;
    final rarity = offer.rarity ?? BoonRarity.common;

    final rawBorderColor = isGold ? GameConstants.imperialGold : rarity.color;
    final isRareBlue = !isGold && rarity == BoonRarity.rare;
    final borderColor = taegeukAccentColor(rawBorderColor);
    final trigramColor = def != null
        ? taegeukAccentColor(def.trigram.color)
        : GameConstants.imperialGold;
    final isGam = def?.trigram == Trigram.gam;

    return Material(
      color: GameConstants.uiLacquer,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 196),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: isRareBlue || isGold || rarity == BoonRarity.epic
                  ? 2.2
                  : 1.6,
            ),
            boxShadow: [
              if (isRareBlue || isGam)
                BoxShadow(
                  color: GameConstants.royalBlue.withValues(alpha: 0.55),
                  blurRadius: 12,
                  spreadRadius: 0.6,
                ),
              if (rarity == BoonRarity.epic || isGold)
                BoxShadow(
                  color: GameConstants.imperialGold.withValues(alpha: 0.25),
                  blurRadius: 10,
                ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top badge row: Trigram symbol + Rarity pill.
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C1018),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: trigramColor, width: 1.3),
                    ),
                    child: Text(
                      isGold ? '₩' : def!.trigram.symbol,
                      style: TextStyle(
                        color: trigramColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const Spacer(),
                  _PillBadge(
                    label: isGold ? 'Ouro' : rarity.displayName,
                    color: borderColor,
                    filled: rarity == BoonRarity.epic || isGold,
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Title.
              Text(
                isGold ? '+${offer.bonusWon} Won' : def!.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: GameConstants.dobokWhite,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 5),

              // Slot badge & action indicator.
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  _PillBadge(
                    label: isGold ? 'Recompensa' : def!.slot.displayName,
                    color: isGold ? GameConstants.imperialGold : trigramColor,
                  ),
                  if (offer.kind == BoonOfferKind.replaceSlot &&
                      replaced != null)
                    _PillBadge(
                      label: 'Substituir ${replaced.name}',
                      color: const Color(0xFFFF7A85),
                    ),
                  if (offer.kind == BoonOfferKind.upgradeOwned)
                    _PillBadge(
                      label: 'Aprimorar (+1 Nível · Nv.${offer.level})',
                      color: const Color(0xFF4CD4B0),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              // Description.
              Text(
                isGold
                    ? 'Todas as bênçãos deste trigrama estão no máximo. Receba +${offer.bonusWon} Won.'
                    : def!.description,
                style: TextStyle(
                  color: GameConstants.dobokWhite.withValues(alpha: 0.88),
                  fontSize: 11,
                  height: 1.32,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10),

              // Bottom CTA strip.
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  isGold
                      ? 'Receber Won →'
                      : (offer.kind == BoonOfferKind.replaceSlot
                            ? 'Trocar Técnica →'
                            : (offer.kind == BoonOfferKind.upgradeOwned
                                  ? 'Evoluir →'
                                  : 'Escolher →')),
                  style: TextStyle(
                    color: borderColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({
    required this.label,
    required this.color,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.24) : const Color(0x990A0D14),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.85), width: 1.0),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color == GameConstants.dobokWhite
              ? GameConstants.dobokWhite
              : color,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
