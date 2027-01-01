import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../game/taegeuk_game.dart';
import '../models/belt_and_meta.dart';
import '../models/boon.dart';
import '../models/run_state.dart';
import 'hud_overlay.dart' show taegeukAccentColor;

String _formatDuration(double? seconds) {
  if (seconds == null || !seconds.isFinite || seconds < 0) return '—';
  final total = seconds.round();
  final mins = total ~/ 60;
  final secs = total % 60;
  return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
}

/// Dojang Altar modal (*Altar de Faixas*) displaying the live Belt Rank strip
/// preview and the 5 independent permanent upgrade tracks.
class AltarModal extends StatelessWidget {
  const AltarModal({
    super.key,
    required this.meta,
    required this.onBuyUpgrade,
    required this.onClose,
  });

  final MetaProgress meta;
  final ValueChanged<AltarUpgradeId> onBuyUpgrade;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final belt = meta.beltRank;
    final maxTotal = AltarUpgradeId.values.fold<int>(
      0,
      (sum, id) => sum + id.maxLevel,
    );
    final progress = (meta.totalUpgradeRanks / maxTotal).clamp(0.0, 1.0);

    return _ModalBackdrop(
      maxWidth: 740,
      title: 'Altar de Faixas',
      icon: Icons.workspace_premium_rounded,
      headerTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CurrencyTag(
            icon: Icons.military_tech_rounded,
            label: '${meta.insignias} Insígnias',
            color: const Color(0xFF4CD4B0),
          ),
          const SizedBox(width: 8),
          _ModalCloseButton(key: const Key('btn_close_altar'), onTap: onClose),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Live belt rank preview banner.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xCC0D111B),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: belt == BeltRank.black
                    ? GameConstants.imperialGold
                    : taegeukAccentColor(belt.beltColor),
                width: 1.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _BeltVisualStrip(rank: belt),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            belt.displayName,
                            style: const TextStyle(
                              color: GameConstants.dobokWhite,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            belt.passiveDescription,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: GameConstants.dobokWhite.withValues(
                                alpha: 0.78,
                              ),
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${meta.totalUpgradeRanks}/$maxTotal',
                      style: const TextStyle(
                        color: GameConstants.imperialGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFF1F2738),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      belt == BeltRank.black
                          ? GameConstants.imperialGold
                          : taegeukAccentColor(belt.beltColor),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final rank in BeltRank.values)
                      _MiniBeltPip(
                        rank: rank,
                        unlocked: meta.totalUpgradeRanks >= rank.minTotalRanks,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 5 upgrade tracks.
          for (final id in AltarUpgradeId.values) ...[
            _AltarUpgradeRow(
              id: id,
              level: meta.levelOf(id),
              cost: meta.nextCost(id),
              canBuy: meta.canBuy(id),
              onBuy: () => onBuyUpgrade(id),
            ),
            const SizedBox(height: 5),
          ],
        ],
      ),
    );
  }
}

class _BeltVisualStrip extends StatelessWidget {
  const _BeltVisualStrip({required this.rank});

  final BeltRank rank;

  @override
  Widget build(BuildContext context) {
    final isBlack = rank == BeltRank.black;
    final outline = isBlack
        ? GameConstants.imperialGold
        : (rank == BeltRank.blue
              ? const Color(0xFF4C96FF)
              : GameConstants.dobokWhite.withValues(alpha: 0.65));

    return Container(
      width: 68,
      height: 22,
      decoration: BoxDecoration(
        color: rank.beltColor,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: outline, width: 1.5),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 4,
            left: 0,
            right: 0,
            child: Container(
              height: 1,
              color: Colors.black.withValues(alpha: 0.25),
            ),
          ),
          Positioned(
            bottom: 4,
            left: 0,
            right: 0,
            child: Container(
              height: 1,
              color: Colors.black.withValues(alpha: 0.25),
            ),
          ),
          Container(
            width: 14,
            height: 22,
            decoration: BoxDecoration(
              color: isBlack
                  ? GameConstants.imperialGold
                  : Color.lerp(rank.beltColor, Colors.black, 0.22),
              border: Border.symmetric(
                vertical: BorderSide(color: outline, width: 1.0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBeltPip extends StatelessWidget {
  const _MiniBeltPip({required this.rank, required this.unlocked});

  final BeltRank rank;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final color = rank == BeltRank.black
        ? GameConstants.imperialGold
        : taegeukAccentColor(rank.beltColor);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 6,
          decoration: BoxDecoration(
            color: unlocked ? rank.beltColor : const Color(0xFF232B3D),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(
              color: unlocked
                  ? color
                  : GameConstants.dobokWhite.withValues(alpha: 0.25),
              width: 1.0,
            ),
          ),
        ),
        const SizedBox(width: 3),
        Text(
          '${rank.minTotalRanks}',
          style: TextStyle(
            color: unlocked
                ? GameConstants.dobokWhite
                : GameConstants.dobokWhite.withValues(alpha: 0.4),
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _AltarUpgradeRow extends StatelessWidget {
  const _AltarUpgradeRow({
    required this.id,
    required this.level,
    required this.cost,
    required this.canBuy,
    required this.onBuy,
  });

  final AltarUpgradeId id;
  final int level;
  final int? cost;
  final bool canBuy;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final isMaxed = cost == null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xAA0C1018),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: canBuy
              ? GameConstants.imperialGold.withValues(alpha: 0.7)
              : GameConstants.dobokWhite.withValues(alpha: 0.16),
          width: 1.1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      id.title,
                      style: const TextStyle(
                        color: GameConstants.dobokWhite,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(id.maxLevel, (i) {
                        final filled = i < level;
                        return Container(
                          width: 9,
                          height: 6,
                          margin: const EdgeInsets.only(right: 3),
                          decoration: BoxDecoration(
                            color: filled
                                ? GameConstants.imperialGold
                                : const Color(0xFF202838),
                            borderRadius: BorderRadius.circular(2),
                            border: Border.all(
                              color: GameConstants.imperialGold.withValues(
                                alpha: filled ? 1.0 : 0.35,
                              ),
                              width: 0.8,
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  id.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: GameConstants.dobokWhite.withValues(alpha: 0.76),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: isMaxed
                ? const Color(0xFF1F2B28)
                : (canBuy
                      ? GameConstants.dancheongJade
                      : const Color(0xFF1D2230)),
            borderRadius: BorderRadius.circular(7),
            child: InkWell(
              key: Key('altar_buy_${id.name}'),
              onTap: canBuy ? onBuy : null,
              borderRadius: BorderRadius.circular(7),
              child: Container(
                width: 94,
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: isMaxed
                        ? const Color(0xFF4CD4B0).withValues(alpha: 0.45)
                        : (canBuy
                              ? const Color(0xFF4CD4B0)
                              : GameConstants.dobokWhite.withValues(
                                  alpha: 0.2,
                                )),
                    width: 1.2,
                  ),
                ),
                child: Text(
                  isMaxed ? 'MÁX.' : '$cost Insíg.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isMaxed
                        ? const Color(0xFF4CD4B0)
                        : (canBuy
                              ? GameConstants.dobokWhite
                              : GameConstants.dobokWhite.withValues(
                                  alpha: 0.42,
                                )),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dojang records board (*Quadro de Recordes*).
class RecordsModal extends StatelessWidget {
  const RecordsModal({super.key, required this.meta, required this.onClose});

  final MetaProgress meta;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return _ModalBackdrop(
      maxWidth: 560,
      title: 'Quadro de Recordes',
      icon: Icons.emoji_events_rounded,
      headerTrailing: _ModalCloseButton(onTap: onClose),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Total de Runs',
                  value: '${meta.totalRuns}',
                  accent: const Color(0xFF4C96FF),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  label: 'Vitórias',
                  value: '${meta.totalWins}',
                  accent: GameConstants.imperialGold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Melhor Sala',
                  value: meta.bestRoom > 0
                      ? 'Sala ${meta.bestRoom}/${GameConstants.totalRooms}'
                      : '—',
                  accent: const Color(0xFF4CD4B0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  label: 'Melhor Tempo',
                  value: _formatDuration(meta.bestClearSeconds),
                  accent: GameConstants.taegeukCrimson,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xAA0C1018),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: GameConstants.imperialGold.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                _BeltVisualStrip(rank: meta.beltRank),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Graduação Atual: ${meta.beltRank.displayName} (${meta.totalUnlockedNodes}/1000 nós na Constelação)',
                    style: const TextStyle(
                      color: GameConstants.dobokWhite,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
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

/// Korean Tea House / Merchant shop modal (*Botequim de Chá*) priced in *Won*.
class MerchantModal extends StatelessWidget {
  const MerchantModal({
    super.key,
    required this.items,
    required this.won,
    required this.onBuyItem,
    required this.onClose,
    this.boons = const [],
  });

  final List<ShopItem> items;
  final int won;
  final ValueChanged<ShopItem> onBuyItem;
  final VoidCallback onClose;
  final List<EquippedBoon> boons;

  @override
  Widget build(BuildContext context) {
    final hasUpgradableBoon = boons.any(
      (b) => b.level < GameConstants.maxBoonLevel,
    );

    return _ModalBackdrop(
      maxWidth: 680,
      title: 'Botequim de Chá',
      icon: Icons.local_cafe_rounded,
      headerTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CurrencyTag(
            icon: Icons.monetization_on_rounded,
            label: '$won Won',
            color: GameConstants.imperialGold,
          ),
          const SizedBox(width: 8),
          _ModalCloseButton(onTap: onClose),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items) ...[
            Builder(
              builder: (context) {
                final blockedScroll =
                    item.kind == ShopItemKind.scrollUpgrade &&
                    !hasUpgradableBoon;
                final affordable = won >= item.priceWon;
                final canBuy = !item.purchased && affordable && !blockedScroll;
                final accent = item.trigram != null
                    ? taegeukAccentColor(item.trigram!.color)
                    : GameConstants.imperialGold;

                return Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xAA0C1018),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: item.purchased
                          ? GameConstants.dobokWhite.withValues(alpha: 0.16)
                          : (canBuy ? accent : accent.withValues(alpha: 0.4)),
                      width: item.trigram == Trigram.gam && !item.purchased
                          ? 1.8
                          : 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      if (item.trigram != null) ...[
                        Text(
                          item.trigram!.symbol,
                          style: TextStyle(
                            color: accent,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 9),
                      ] else ...[
                        Icon(
                          switch (item.kind) {
                            ShopItemKind.insignia =>
                              Icons.military_tech_rounded,
                            ShopItemKind.scrollUpgrade =>
                              Icons.auto_stories_rounded,
                            _ => Icons.emoji_food_beverage_rounded,
                          },
                          color: accent,
                          size: 18,
                        ),
                        const SizedBox(width: 9),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.title,
                              style: TextStyle(
                                color: item.purchased
                                    ? GameConstants.dobokWhite.withValues(
                                        alpha: 0.45,
                                      )
                                    : GameConstants.dobokWhite,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              item.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: GameConstants.dobokWhite.withValues(
                                  alpha: item.purchased ? 0.35 : 0.78,
                                ),
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Material(
                        color: item.purchased
                            ? const Color(0xFF1A202C)
                            : (canBuy
                                  ? GameConstants.taegeukCrimson
                                  : const Color(0xFF1C202B)),
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          key: Key('shop_buy_${item.id}'),
                          onTap: canBuy ? () => onBuyItem(item) : null,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 96,
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: canBuy
                                    ? GameConstants.imperialGold
                                    : GameConstants.dobokWhite.withValues(
                                        alpha: 0.2,
                                      ),
                                width: 1.2,
                              ),
                            ),
                            child: Text(
                              item.purchased
                                  ? 'Comprado'
                                  : (blockedScroll
                                        ? 'Sem melhorias'
                                        : '${item.priceWon} Won'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: canBuy
                                    ? GameConstants.dobokWhite
                                    : GameConstants.dobokWhite.withValues(
                                        alpha: 0.45,
                                      ),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Pause menu (*Pausa*) showing audio/haptics toggles, navigation, and active Boon build.
class PauseModal extends StatelessWidget {
  const PauseModal({
    super.key,
    required this.hud,
    required this.onResume,
    required this.onRestartRun,
    required this.onReturnToDojang,
    required this.onUpdateSettings,
  });

  final HudSnapshot hud;
  final VoidCallback onResume;
  final VoidCallback onRestartRun;
  final VoidCallback onReturnToDojang;
  final void Function({bool? sfx, bool? music, bool? haptics}) onUpdateSettings;

  @override
  Widget build(BuildContext context) {
    return _ModalBackdrop(
      maxWidth: 720,
      title: 'Pausa',
      icon: Icons.pause_circle_outline_rounded,
      headerTrailing: _ModalCloseButton(onTap: onResume),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left: Settings & actions.
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _ToggleRow(
                  key: const Key('toggle_sfx'),
                  icon: Icons.volume_up_rounded,
                  label: 'Efeitos Sonoros (SFX)',
                  value: hud.sfxEnabled,
                  onTap: () => onUpdateSettings(sfx: !hud.sfxEnabled),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const Key('toggle_music'),
                  icon: Icons.music_note_rounded,
                  label: 'Música',
                  value: hud.musicEnabled,
                  onTap: () => onUpdateSettings(music: !hud.musicEnabled),
                ),
                const SizedBox(height: 6),
                _ToggleRow(
                  key: const Key('toggle_haptics'),
                  icon: Icons.vibration_rounded,
                  label: 'Vibração',
                  value: hud.hapticsEnabled,
                  onTap: () => onUpdateSettings(haptics: !hud.hapticsEnabled),
                ),
                const SizedBox(height: 10),
                _ActionStripButton(
                  label: 'Continuar',
                  color: GameConstants.dancheongJade,
                  border: const Color(0xFF4CD4B0),
                  onTap: onResume,
                ),
                const SizedBox(height: 6),
                _ActionStripButton(
                  label: hud.inDojang ? 'Nova Run' : 'Reiniciar Run',
                  color: GameConstants.royalBlue,
                  border: const Color(0xFF4C96FF),
                  onTap: onRestartRun,
                ),
                const SizedBox(height: 6),
                _ActionStripButton(
                  label: 'Voltar ao Dojang',
                  color: const Color(0xFF2B1A20),
                  border: GameConstants.taegeukCrimson,
                  onTap: onReturnToDojang,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Right: Active Boon build.
          Expanded(
            flex: 6,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xAA0C1018),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: GameConstants.imperialGold.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Bênçãos Ativas (${hud.boons.length})',
                    style: const TextStyle(
                      color: GameConstants.imperialGold,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (hud.boons.isEmpty)
                    Text(
                      'Nenhuma bênção equipada ainda.',
                      style: TextStyle(
                        color: GameConstants.dobokWhite.withValues(alpha: 0.6),
                        fontSize: 11,
                      ),
                    )
                  else
                    for (final boon in hud.boons) ...[
                      _EquippedBoonTile(boon: boon),
                      const SizedBox(height: 4),
                    ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Victory / Defeat run summary (*Vitória!* / *Derrota*).
class RunSummaryModal extends StatelessWidget {
  const RunSummaryModal({
    super.key,
    required this.summary,
    required this.onReturnToDojang,
    required this.onNewRun,
  });

  final RunSummaryData summary;
  final VoidCallback onReturnToDojang;
  final VoidCallback onNewRun;

  @override
  Widget build(BuildContext context) {
    final accent = summary.victory
        ? GameConstants.imperialGold
        : GameConstants.taegeukCrimson;

    return _ModalBackdrop(
      maxWidth: 660,
      title: summary.victory ? 'Vitória!' : 'Derrota',
      icon: summary.victory
          ? Icons.emoji_events_rounded
          : Icons.sports_martial_arts_rounded,
      accentColor: accent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              if (summary.newBestRoom) const _RecordTag('NOVO RECORDE DE SALA'),
              if (summary.newBestTime)
                const _RecordTag('NOVO RECORDE DE TEMPO'),
            ],
          ),
          if (summary.newBestRoom || summary.newBestTime)
            const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Salas',
                  value: '${summary.roomsCleared}/${summary.totalRooms}',
                  accent: const Color(0xFF4C96FF),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _StatTile(
                  label: 'Inimigos',
                  value: '${summary.enemiesDefeated}',
                  accent: GameConstants.taegeukCrimson,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _StatTile(
                  label: 'Tempo',
                  value: _formatDuration(summary.elapsedSeconds),
                  accent: GameConstants.dobokWhite,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _StatTile(
                  label: 'Insígnias',
                  value: '+${summary.insigniasEarned}',
                  accent: const Color(0xFF4CD4B0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (summary.boons.isNotEmpty) ...[
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final boon in summary.boons)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xAA0C1018),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: taegeukAccentColor(
                          boon.definition.trigram.color,
                        ),
                        width: 1.1,
                      ),
                    ),
                    child: Text(
                      boon.definition.name,
                      style: const TextStyle(
                        color: GameConstants.dobokWhite,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: _ActionStripButton(
                  label: 'Voltar ao Dojang',
                  color: const Color(0xFF1E2940),
                  border: const Color(0xFF4C96FF),
                  onTap: onReturnToDojang,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionStripButton(
                  label: 'Nova Run',
                  color: GameConstants.taegeukCrimson,
                  border: GameConstants.imperialGold,
                  onTap: onNewRun,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModalBackdrop extends StatelessWidget {
  const _ModalBackdrop({
    required this.maxWidth,
    required this.title,
    required this.icon,
    required this.child,
    this.headerTrailing,
    this.accentColor = GameConstants.imperialGold,
  });

  final double maxWidth;
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? headerTrailing;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xBA0C1018),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: GameConstants.uiLacquer,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: accentColor, width: 2.0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 18,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(icon, color: accentColor, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: GameConstants.dobokWhite,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        ?headerTrailing,
                      ],
                    ),
                    const SizedBox(height: 8),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModalCloseButton extends StatelessWidget {
  const _ModalCloseButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF281920),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: GameConstants.taegeukCrimson, width: 1.3),
          ),
          child: const Icon(
            Icons.close_rounded,
            color: GameConstants.dobokWhite,
            size: 18,
          ),
        ),
      ),
    );
  }
}

class _CurrencyTag extends StatelessWidget {
  const _CurrencyTag({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xCC0A0D14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xAA0C1018),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.65), width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: GameConstants.dobokWhite.withValues(alpha: 0.68),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: accent,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xAA0C1018),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: value
                  ? const Color(0xFF4CD4B0).withValues(alpha: 0.7)
                  : GameConstants.dobokWhite.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: value
                    ? const Color(0xFF4CD4B0)
                    : GameConstants.dobokWhite.withValues(alpha: 0.45),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: GameConstants.dobokWhite,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                value ? 'LIG.' : 'DESL.',
                style: TextStyle(
                  color: value
                      ? const Color(0xFF4CD4B0)
                      : GameConstants.dobokWhite.withValues(alpha: 0.45),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionStripButton extends StatelessWidget {
  const _ActionStripButton({
    required this.label,
    required this.color,
    required this.border,
    required this.onTap,
  });

  final String label;
  final Color color;
  final Color border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: border, width: 1.4),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: GameConstants.dobokWhite,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }
}

class _EquippedBoonTile extends StatelessWidget {
  const _EquippedBoonTile({required this.boon});

  final EquippedBoon boon;

  @override
  Widget build(BuildContext context) {
    final def = boon.definition;
    final accent = taegeukAccentColor(def.trigram.color);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF141824),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent.withValues(alpha: 0.7), width: 1.0),
      ),
      child: Row(
        children: [
          Text(
            def.trigram.symbol,
            style: TextStyle(
              color: accent,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              def.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: GameConstants.dobokWhite,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '${def.slot.displayName} · Nv.${boon.level}',
            style: TextStyle(
              color: taegeukAccentColor(boon.rarity.color),
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordTag extends StatelessWidget {
  const _RecordTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: GameConstants.imperialGold.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: GameConstants.imperialGold, width: 1.1),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: GameConstants.imperialGold,
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
