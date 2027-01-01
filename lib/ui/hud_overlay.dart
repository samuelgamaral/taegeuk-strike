import 'dart:math' show max;

import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../game/taegeuk_game.dart';
import '../models/belt_and_meta.dart';
import '../models/boon.dart';
import 'boon_artwork.dart';

/// Shared contrast helper so Gam / Raro royal-blue borders & badges pop
/// crisply against the translucent `#E6141824` lacquer surfaces.
Color taegeukAccentColor(Color color) {
  if (color == GameConstants.royalBlue) {
    return const Color(0xFF4C96FF);
  }
  return color;
}

/// Safe-area-padded combat & Dojang HUD positioned cleanly along the top edge.
///
/// Passive indicators sit inside [IgnorePointer] so touches near the top-left
/// always flow straight through to the floating joystick.
class HudOverlay extends StatelessWidget {
  const HudOverlay({
    super.key,
    required this.hud,
    required this.onPause,
    this.boonCelebration,
  });

  final HudSnapshot hud;
  final VoidCallback onPause;
  final BoonCelebrationData? boonCelebration;

  @override
  Widget build(BuildContext context) {
    final showBoss = hud.bossName != null && hud.bossMaxHp > 0;
    final showDummy = hud.inDojang && (hud.dummyCombo > 0 || hud.dummyDps > 0);
    final activeBoons = hud.boons.take(6).toList(growable: false);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _PlayerVitalsPanel(hud: hud),
                          if (activeBoons.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 4,
                              children: [
                                for (final boon in activeBoons)
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      BoonArtwork(
                                        boonId: boon.id,
                                        rarity: boon.rarity,
                                        size: 20,
                                        compact: true,
                                      ),
                                      if (boon.level > 1)
                                        Positioned(
                                          right: -2,
                                          bottom: -2,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 2.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: GameConstants.inkBlack,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: GameConstants.imperialGold,
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Text(
                                              '${boon.level}',
                                              style: const TextStyle(
                                                color: GameConstants.imperialGold,
                                                fontSize: 7.5,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (showBoss) _BossBanner(hud: hud),
                            if (showDummy) _DummyMeterBanner(hud: hud),
                            if (boonCelebration != null) ...[
                              if (showBoss || showDummy)
                                const SizedBox(height: 4),
                              BoonCelebrationBanner(data: boonCelebration!),
                            ] else if (hud.toastMessage != null) ...[
                              if (showBoss || showDummy)
                                const SizedBox(height: 4),
                              _ToastBanner(message: hud.toastMessage!),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Reserve exact space for the interactive Pause button.
                      _RoomAndCurrencyPanel(hud: hud),
                      const SizedBox(width: 46),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(top: 0, right: 0, child: _PauseButton(onTap: onPause)),
          ],
        ),
      ),
    );
  }
}

class _PlayerVitalsPanel extends StatelessWidget {
  const _PlayerVitalsPanel({required this.hud});

  final HudSnapshot hud;

  @override
  Widget build(BuildContext context) {
    final safeMaxHp = hud.maxHp > 0 ? hud.maxHp : 1;
    final hp = max(0, hud.hp);
    final shield = max(0, hud.shield);
    final totalPool = (hp + shield) > safeMaxHp ? (hp + shield) : safeMaxHp;
    final hpRatio = (hp / totalPool).clamp(0.0, 1.0);
    final combinedRatio = ((hp + shield) / totalPool).clamp(0.0, 1.0);
    final furyRatio = (hud.furyGauge / 100.0).clamp(0.0, 1.0);
    final furyFull = hud.furyGauge >= 100.0;

    return Container(
      width: 210,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: GameConstants.uiLacquer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: furyFull
              ? GameConstants.imperialGold
              : GameConstants.imperialGold.withValues(alpha: 0.55),
          width: furyFull ? 1.8 : 1.3,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _BeltChip(rank: hud.beltRank),
              const Spacer(),
              if (hud.revivesLeft > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    hud.revivesLeft,
                    (_) => const Padding(
                      padding: EdgeInsets.only(left: 3),
                      child: Icon(
                        Icons.favorite_rounded,
                        size: 13,
                        color: GameConstants.imperialGold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          // HP + Shield Bar
          Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                key: const Key('hud_hp_track'),
                width: double.infinity,
                height: 14,
                decoration: BoxDecoration(
                  color: const Color(0xFF0A0D14),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: GameConstants.dobokWhite.withValues(alpha: 0.25),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (shield > 0 && combinedRatio > 0.0)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: combinedRatio,
                            heightFactor: 1.0,
                            child: Container(
                              key: const Key('hud_shield_fill'),
                              color: const Color(0xFF4C96FF),
                            ),
                          ),
                        ),
                      if (hpRatio > 0.0)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: hpRatio,
                            heightFactor: 1.0,
                            child: Container(
                              key: const Key('hud_hp_fill'),
                              color: GameConstants.taegeukCrimson,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Row(
                    children: [
                      Text(
                        '$hp/${hud.maxHp}',
                        style: const TextStyle(
                          color: GameConstants.dobokWhite,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          shadows: [
                            Shadow(color: Color(0xCC000000), blurRadius: 2),
                          ],
                        ),
                      ),
                      if (shield > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          '+$shield',
                          style: const TextStyle(
                            color: Color(0xFF8CC0FF),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                      const Spacer(),
                      if (hud.isCounterReady)
                        const Text(
                          'CONTRA!',
                          style: TextStyle(
                            color: GameConstants.imperialGold,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Fury Bar
          Row(
            children: [
              Text(
                furyFull ? 'FÚRIA' : 'Taegeuk',
                style: TextStyle(
                  color: furyFull
                      ? GameConstants.imperialGold
                      : GameConstants.dobokWhite.withValues(alpha: 0.72),
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0D14),
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: GameConstants.imperialGold.withValues(alpha: 0.4),
                      width: 0.8,
                    ),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: furyRatio,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: furyFull
                            ? GameConstants.imperialGold
                            : Color.lerp(
                                const Color(0xFF4C96FF),
                                GameConstants.imperialGold,
                                furyRatio,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BeltChip extends StatelessWidget {
  const _BeltChip({required this.rank});

  final BeltRank rank;

  @override
  Widget build(BuildContext context) {
    final isBlack = rank == BeltRank.black;
    final stripBorder = isBlack
        ? GameConstants.imperialGold
        : (rank == BeltRank.blue
              ? const Color(0xFF4C96FF)
              : GameConstants.dobokWhite.withValues(alpha: 0.6));

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 8,
          decoration: BoxDecoration(
            color: rank.beltColor,
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: stripBorder, width: 1.0),
          ),
          child: Center(
            child: Container(
              width: 4,
              height: 8,
              color: isBlack
                  ? GameConstants.imperialGold
                  : GameConstants.inkBlack.withValues(alpha: 0.35),
            ),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          rank.displayName,
          style: const TextStyle(
            color: GameConstants.dobokWhite,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _RoomAndCurrencyPanel extends StatelessWidget {
  const _RoomAndCurrencyPanel({required this.hud});

  final HudSnapshot hud;

  @override
  Widget build(BuildContext context) {
    final roomLabel = hud.inDojang
        ? 'Dojang'
        : 'Sala ${hud.roomIndex}/${hud.totalRooms} · ${hud.biome.displayName}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: GameConstants.uiLacquer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: GameConstants.imperialGold.withValues(alpha: 0.55),
          width: 1.3,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            roomLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: GameConstants.dobokWhite,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.monetization_on_rounded,
                size: 12,
                color: GameConstants.imperialGold,
              ),
              const SizedBox(width: 3),
              Text(
                '${hud.won}',
                style: const TextStyle(
                  color: GameConstants.imperialGold,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 9),
              const Icon(
                Icons.military_tech_rounded,
                size: 13,
                color: Color(0xFF4CD4B0),
              ),
              const SizedBox(width: 2),
              Text(
                hud.pendingInsignias > 0 && !hud.inDojang
                    ? '${hud.totalInsignias} (+${hud.pendingInsignias})'
                    : '${hud.totalInsignias}',
                style: const TextStyle(
                  color: Color(0xFF4CD4B0),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BossBanner extends StatelessWidget {
  const _BossBanner({required this.hud});

  final HudSnapshot hud;

  @override
  Widget build(BuildContext context) {
    final ratio = hud.bossMaxHp > 0
        ? (hud.bossHp / hud.bossMaxHp).clamp(0.0, 1.0)
        : 0.0;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: GameConstants.uiLacquer,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: GameConstants.taegeukCrimson, width: 1.8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    hud.bossName ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: GameConstants.dobokWhite,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                if (hud.bossPhase > 1) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: GameConstants.taegeukCrimson,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'F${hud.bossPhase}',
                      style: const TextStyle(
                        color: GameConstants.imperialGold,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Container(
                height: 8,
                color: const Color(0xFF0A0D14),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: ratio,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          GameConstants.taegeukCrimson,
                          GameConstants.imperialGold,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DummyMeterBanner extends StatelessWidget {
  const _DummyMeterBanner({required this.hud});

  final HudSnapshot hud;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: GameConstants.uiLacquer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF4C96FF), width: 1.4),
      ),
      child: Text(
        '${hud.dummyCombo}x Combo · ${hud.dummyDps.toStringAsFixed(0)} DPS',
        maxLines: 1,
        style: const TextStyle(
          color: GameConstants.dobokWhite,
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _ToastBanner extends StatelessWidget {
  const _ToastBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: GameConstants.uiLacquer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GameConstants.imperialGold, width: 1.3),
      ),
      child: Text(
        message,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: GameConstants.imperialGold,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _PauseButton extends StatelessWidget {
  const _PauseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: GameConstants.uiLacquer,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: const Key('btn_pause'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: GameConstants.imperialGold.withValues(alpha: 0.8),
              width: 1.5,
            ),
          ),
          child: const Icon(
            Icons.pause_rounded,
            color: GameConstants.dobokWhite,
            size: 22,
          ),
        ),
      ),
    );
  }
}

/// Prominent transient banner shown in the top-center HUD for `1.6s` when a
/// run Boon is acquired, swapped, or upgraded.
class BoonCelebrationBanner extends StatelessWidget {
  const BoonCelebrationBanner({super.key, required this.data});

  final BoonCelebrationData data;

  @override
  Widget build(BuildContext context) {
    final borderColor = taegeukAccentColor(data.accentColor);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: GameConstants.uiLacquer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1.8),
        boxShadow: [
          BoxShadow(
            color: borderColor.withValues(alpha: 0.45),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BoonArtwork(
            boonId: data.boonId,
            isGold: data.isGold,
            rarity: data.rarity ?? BoonRarity.common,
            size: 32,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  data.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: GameConstants.dobokWhite,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.3,
                  ),
                ),
                Text(
                  data.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: borderColor,
                    fontSize: 9.0,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
