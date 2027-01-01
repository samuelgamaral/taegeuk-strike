import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../models/boon.dart';
import 'boon_artwork.dart';
import 'hud_overlay.dart' show taegeukAccentColor;

/// 3-card Hades-style Trigram Boon picker with dramatic entrance cascade,
/// rotating god rays, elemental particles, shimmer, and 320ms selection burst.
class BoonModal extends StatefulWidget {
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
  State<BoonModal> createState() => _BoonModalState();
}

class _BoonModalState extends State<BoonModal> with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _ambientController;
  late final AnimationController _burstController;
  Timer? _commitTimer;
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
    _burstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void dispose() {
    _commitTimer?.cancel();
    _entranceController.dispose();
    _ambientController.dispose();
    _burstController.dispose();
    super.dispose();
  }

  void _handleSelect(int index) {
    if (_selectedIndex != null) return;
    final offer = widget.offers[index];
    if (MediaQuery.disableAnimationsOf(context)) {
      _selectedIndex = index;
      widget.onSelect(offer);
      return;
    }
    setState(() => _selectedIndex = index);
    _burstController.forward(from: 0.0);
    _commitTimer = Timer(const Duration(milliseconds: 320), () {
      if (mounted) {
        widget.onSelect(offer);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeTrigram =
        widget.trigram ??
        widget.offers
            .where((o) => o.definition != null)
            .firstOrNull
            ?.definition
            ?.trigram;
    final headerColor = activeTrigram != null
        ? taegeukAccentColor(activeTrigram.color)
        : GameConstants.imperialGold;

    return _AnimatedOfferModalShell(
      accentColor: headerColor,
      entrance: _entranceController,
      ambient: _ambientController,
      burst: _burstController,
      selectedIndex: _selectedIndex,
      maxWidth: 760,
      header: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (activeTrigram != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: GameConstants.uiLacquer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: headerColor, width: 1.8),
                boxShadow: [
                  BoxShadow(
                    color: headerColor.withValues(alpha: 0.45),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Text(
                activeTrigram.symbol,
                style: TextStyle(
                  color: headerColor,
                  fontSize: 18,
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
                    fontSize: 17.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
                if (activeTrigram != null)
                  Text(
                    '${activeTrigram.elementName} · Escolha 1 técnica',
                    style: TextStyle(
                      color: headerColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      cardCount: widget.offers.length,
      cardBuilder: (context, i, phase, burstValue) {
        final offer = widget.offers[i];
        return _BoonOfferCard(
          key: Key('boon_card_$i'),
          offer: offer,
          phase: phase,
          isSelected: _selectedIndex == i,
          isDimmed: _selectedIndex != null && _selectedIndex != i,
          burstProgress: _selectedIndex == i ? burstValue : 0.0,
          stampLabel: switch (offer.kind) {
            BoonOfferKind.replaceSlot => 'TROCADO!',
            BoonOfferKind.upgradeOwned => 'EVOLUÍDO!',
            BoonOfferKind.newBoon || BoonOfferKind.goldFallback => 'ADQUIRIDO!',
          },
          onTap: () => _handleSelect(i),
        );
      },
    );
  }
}

/// 3-card *Pergaminho de Técnica* upgrade picker for already owned Boons.
class ScrollUpgradeModal extends StatefulWidget {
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
  State<ScrollUpgradeModal> createState() => _ScrollUpgradeModalState();
}

class _ScrollUpgradeModalState extends State<ScrollUpgradeModal>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _ambientController;
  late final AnimationController _burstController;
  Timer? _commitTimer;
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
    _burstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void dispose() {
    _commitTimer?.cancel();
    _entranceController.dispose();
    _ambientController.dispose();
    _burstController.dispose();
    super.dispose();
  }

  void _handleSelect(int index, BoonId boonId) {
    if (_selectedIndex != null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _selectedIndex = index;
      widget.onSelectBoon(boonId);
      return;
    }
    setState(() => _selectedIndex = index);
    _burstController.forward(from: 0.0);
    _commitTimer = Timer(const Duration(milliseconds: 320), () {
      if (mounted) {
        widget.onSelectBoon(boonId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final upgradable = widget.ownedBoons
        .where((b) => b.level < GameConstants.maxBoonLevel)
        .take(3)
        .toList(growable: false);

    if (upgradable.isEmpty) {
      return ColoredBox(
        color: const Color(0xBA0C1018),
        child: SafeArea(
          child: Center(
            child: Container(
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
                  if (widget.onClose != null) ...[
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: widget.onClose,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: GameConstants.taegeukCrimson,
                        foregroundColor: GameConstants.dobokWhite,
                      ),
                      child: const Text('Continuar'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return _AnimatedOfferModalShell(
      accentColor: GameConstants.imperialGold,
      entrance: _entranceController,
      ambient: _ambientController,
      burst: _burstController,
      selectedIndex: _selectedIndex,
      maxWidth: 740,
      header: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.auto_stories_rounded,
                color: GameConstants.imperialGold,
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Pergaminho de Técnica',
                style: TextStyle(
                  color: GameConstants.dobokWhite,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          SizedBox(height: 2),
          Text(
            'Aprimore uma bênção em +1 Nível (+15% de potência)',
            style: TextStyle(
              color: GameConstants.imperialGold,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      cardCount: upgradable.length,
      cardBuilder: (context, i, phase, burstValue) {
        final boon = upgradable[i];
        return _BoonOfferCard(
          key: Key('scroll_card_$i'),
          offer: BoonOffer.upgradeOwned(
            boonId: boon.id,
            rarity: boon.rarity,
            level: boon.level + 1,
          ),
          phase: phase,
          isSelected: _selectedIndex == i,
          isDimmed: _selectedIndex != null && _selectedIndex != i,
          burstProgress: _selectedIndex == i ? burstValue : 0.0,
          stampLabel: 'EVOLUÍDO!',
          onTap: () => _handleSelect(i, boon.id),
        );
      },
    );
  }
}

class _AnimatedOfferModalShell extends StatelessWidget {
  const _AnimatedOfferModalShell({
    required this.accentColor,
    required this.entrance,
    required this.ambient,
    required this.burst,
    required this.selectedIndex,
    required this.maxWidth,
    required this.header,
    required this.cardCount,
    required this.cardBuilder,
  });

  final Color accentColor;
  final AnimationController entrance;
  final AnimationController ambient;
  final AnimationController burst;
  final int? selectedIndex;
  final double maxWidth;
  final Widget header;
  final int cardCount;
  final Widget Function(
    BuildContext context,
    int index,
    double phase,
    double burstValue,
  )
  cardBuilder;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([entrance, ambient, burst]),
      builder: (context, _) {
        final phase = ambient.value;
        final enterT = entrance.value;
        final burstT = burst.value;

        return Stack(
          fit: StackFit.expand,
          children: [
            // Translucent vignette + god rays + elemental floating motes.
            IgnorePointer(
              child: CustomPaint(
                painter: _ModalBackdropPainter(
                  accentColor: accentColor,
                  phase: phase,
                  fadeIn: enterT.clamp(0.0, 1.0),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Opacity(
                          opacity: Curves.easeOut.transform(
                            (enterT / 0.65).clamp(0.0, 1.0),
                          ),
                          child: Transform.translate(
                            offset: Offset(0, (1.0 - enterT) * -14),
                            child: header,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < cardCount; i++) ...[
                              if (i > 0) const SizedBox(width: 10),
                              Expanded(
                                child: _StaggeredCardWrapper(
                                  index: i,
                                  entranceValue: enterT,
                                  child: cardBuilder(context, i, phase, burstT),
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
          ],
        );
      },
    );
  }
}

class _StaggeredCardWrapper extends StatelessWidget {
  const _StaggeredCardWrapper({
    required this.index,
    required this.entranceValue,
    required this.child,
  });

  final int index;
  final double entranceValue;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // 0ms, 85ms, 170ms stagger over 420ms entrance.
    final start = (index * 85.0 / 420.0).clamp(0.0, 0.55);
    final raw = ((entranceValue - start) / (1.0 - start)).clamp(0.0, 1.0);
    final spring = Curves.easeOutBack.transform(raw);
    final tilt = (1.0 - raw) * 0.28;

    return Opacity(
      opacity: raw.clamp(0.0, 1.0),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateX(tilt)
          ..scaleByDouble(
            0.90 + 0.10 * spring,
            0.90 + 0.10 * spring,
            1.0,
            1.0,
          ),
        child: Transform.translate(
          offset: Offset(0, (1.0 - spring) * 26),
          child: child,
        ),
      ),
    );
  }
}

class _ModalBackdropPainter extends CustomPainter {
  const _ModalBackdropPainter({
    required this.accentColor,
    required this.phase,
    required this.fadeIn,
  });

  final Color accentColor;
  final double phase;
  final double fadeIn;

  @override
  void paint(Canvas canvas, Size size) {
    // Lacquer vignette background.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color(0xC2090D16).withValues(alpha: 0.78 * fadeIn + 0.12),
    );

    final center = Offset(size.width * 0.5, size.height * 0.18);
    final maxR = max(size.width, size.height) * 0.9;

    // Rotating subtle god rays.
    final rayCount = 10;
    for (var i = 0; i < rayCount; i++) {
      final a = phase * 2 * pi * 0.12 + i * (2 * pi / rayCount);
      final ray = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(center.dx + cos(a - 0.10) * maxR, center.dy + sin(a - 0.10) * maxR)
        ..lineTo(center.dx + cos(a + 0.10) * maxR, center.dy + sin(a + 0.10) * maxR)
        ..close();
      canvas.drawPath(
        ray,
        Paint()..color = accentColor.withValues(alpha: 0.055 * fadeIn),
      );
    }

    // Drifting ambient elemental particles.
    for (var i = 0; i < 18; i++) {
      final seed = i * 37.3;
      final px = ((seed * 19.7 + phase * 30 * (i.isEven ? 1 : -1)) % size.width);
      final py = (size.height - ((phase * size.height * (0.4 + (i % 4) * 0.15) + seed * 11) % size.height));
      final r = 1.4 + (i % 3) * 0.9;
      canvas.drawCircle(
        Offset(px, py),
        r,
        Paint()..color = accentColor.withValues(alpha: 0.22 + 0.18 * sin(phase * 2 * pi + seed)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ModalBackdropPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.fadeIn != fadeIn ||
        oldDelegate.accentColor != accentColor;
  }
}

class _BoonOfferCard extends StatelessWidget {
  const _BoonOfferCard({
    super.key,
    required this.offer,
    required this.phase,
    required this.isSelected,
    required this.isDimmed,
    required this.burstProgress,
    required this.stampLabel,
    required this.onTap,
  });

  final BoonOffer offer;
  final double phase;
  final bool isSelected;
  final bool isDimmed;
  final double burstProgress;
  final String stampLabel;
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
    final showShimmer = isGold || rarity == BoonRarity.rare || rarity == BoonRarity.epic;

    final scale = isSelected
        ? 1.0 + 0.08 * sin(min(1.0, burstProgress * 1.4) * pi * 0.7)
        : (isDimmed ? 0.94 : 1.0);
    final opacity = isDimmed ? 0.22 : 1.0;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 140),
      opacity: opacity,
      child: Transform.scale(
        scale: scale,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Material(
              color: GameConstants.uiLacquer,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    children: [
                      Container(
                        constraints: const BoxConstraints(minHeight: 204),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? Colors.white : borderColor,
                            width: isSelected || isRareBlue || isGold || rarity == BoonRarity.epic
                                ? 2.3
                                : 1.6,
                          ),
                          boxShadow: [
                            if (isRareBlue)
                              BoxShadow(
                                color: GameConstants.royalBlue.withValues(alpha: 0.55),
                                blurRadius: 12,
                              ),
                            if (rarity == BoonRarity.epic || isGold || isSelected)
                              BoxShadow(
                                color: borderColor.withValues(alpha: isSelected ? 0.65 : 0.30),
                                blurRadius: isSelected ? 18 : 11,
                              ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Top row: trigram chip + rarity pill.
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0C1018),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: trigramColor, width: 1.2),
                                  ),
                                  child: Text(
                                    isGold ? '₩' : def!.trigram.symbol,
                                    style: TextStyle(
                                      color: trigramColor,
                                      fontSize: 12.5,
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
                            const SizedBox(height: 6),

                            // Centered animated BoonArtwork medallion.
                            Center(
                              child: BoonArtwork(
                                boonId: offer.boonId,
                                isGold: isGold,
                                rarity: rarity,
                                phase: phase,
                                size: 54,
                              ),
                            ),
                            const SizedBox(height: 6),

                            // Title.
                            Text(
                              isGold ? '+${offer.bonusWon} Won' : def!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: GameConstants.dobokWhite,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 4),

                            // Slot & swap/upgrade badges.
                            Wrap(
                              spacing: 4,
                              runSpacing: 3,
                              children: [
                                _PillBadge(
                                  label: isGold ? 'Recompensa' : def!.slot.displayName,
                                  color: isGold ? GameConstants.imperialGold : trigramColor,
                                ),
                                if (offer.kind == BoonOfferKind.replaceSlot && replaced != null)
                                  _PillBadge(
                                    label: 'Trocar ${replaced.name}',
                                    color: const Color(0xFFFF7A85),
                                  ),
                                if (offer.kind == BoonOfferKind.upgradeOwned)
                                  _PillBadge(
                                    label: 'Nv.${offer.level}',
                                    color: const Color(0xFF4CD4B0),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 5),

                            // Concise description.
                            Text(
                              isGold
                                  ? 'Receba +${offer.bonusWon} Won nesta sala.'
                                  : def!.description,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: GameConstants.dobokWhite.withValues(alpha: 0.86),
                                fontSize: 10,
                                height: 1.24,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 6),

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
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Diagonal shimmer sweep for Rare / Epic / Gold cards.
                      if (showShimmer && !isSelected)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _ShimmerPainter(
                                progress: phase,
                                color: borderColor,
                              ),
                            ),
                          ),
                        ),

                      // Selection white/gold flash overlay.
                      if (isSelected)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ColoredBox(
                              color: Colors.white.withValues(
                                alpha: ((1.0 - burstProgress) * 0.42).clamp(0.0, 0.42),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // Selection radial burst particles + shockwave rings + stamp.
            if (isSelected) ...[
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _SelectionBurstPainter(
                      progress: burstProgress,
                      color: borderColor,
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: Transform.scale(
                  scale: 0.72 + 0.36 * Curves.easeOutBack.transform(burstProgress.clamp(0.0, 1.0)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xEE141824),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: GameConstants.imperialGold, width: 2.0),
                      boxShadow: [
                        BoxShadow(
                          color: borderColor.withValues(alpha: 0.75),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                    child: Text(
                      stampLabel,
                      style: const TextStyle(
                        color: GameConstants.imperialGold,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShimmerPainter extends CustomPainter {
  const _ShimmerPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sweepX = -size.width * 0.6 + progress * size.width * 2.2;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          color.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.14),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(sweepX, 0, size.width * 0.45, size.height));
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _ShimmerPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _SelectionBurstPainter extends CustomPainter {
  const _SelectionBurstPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.42);
    final maxR = max(size.width, size.height) * 0.72;
    final inv = (1.0 - progress).clamp(0.0, 1.0);

    // 2 expanding shockwave rings.
    for (var ring = 0; ring < 2; ring++) {
      final rp = (progress - ring * 0.14).clamp(0.0, 1.0);
      if (rp <= 0.0) continue;
      canvas.drawCircle(
        center,
        rp * maxR * (ring == 0 ? 1.0 : 0.76),
        Paint()
          ..color = (ring == 0 ? color : GameConstants.imperialGold)
              .withValues(alpha: (1.0 - rp) * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (ring == 0 ? 4.0 : 2.5) * (1.0 - rp),
      );
    }

    // ~20 radial burst particles.
    const count = 20;
    for (var i = 0; i < count; i++) {
      final a = i * (2 * pi / count) + (i % 2) * 0.08;
      final dist = (0.18 + 0.82 * Curves.easeOutCubic.transform(progress)) *
          maxR *
          (0.62 + (i % 3) * 0.18);
      final pos = center + Offset(cos(a) * dist, sin(a) * dist);
      canvas.drawCircle(
        pos,
        (i % 2 == 0 ? 3.5 : 2.4) * inv,
        Paint()
          ..color = (i % 3 == 0 ? Colors.white : (i.isEven ? color : GameConstants.imperialGold))
              .withValues(alpha: inv),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SelectionBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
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
      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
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
          color: color,
          fontSize: 9.0,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
