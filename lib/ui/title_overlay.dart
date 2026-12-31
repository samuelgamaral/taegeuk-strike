import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';

/// Korean-styled title screen layered over the live Dojang canvas.
///
/// Surfaces `"Continuar Run (Sala X/9)"` and `"Abandonar Run"` only when a saved
/// room-boundary checkpoint exists.
class TitleOverlay extends StatelessWidget {
  const TitleOverlay({
    super.key,
    required this.hasSavedRun,
    this.savedRunRoomIndex,
    this.totalRooms = GameConstants.totalRooms,
    required this.onEnterDojang,
    required this.onContinueRun,
    required this.onAbandonRun,
    this.onOpenRecords,
    this.sfxEnabled = true,
    this.onToggleAudio,
  });

  final bool hasSavedRun;
  final int? savedRunRoomIndex;
  final int totalRooms;
  final VoidCallback onEnterDojang;
  final VoidCallback onContinueRun;
  final VoidCallback onAbandonRun;
  final VoidCallback? onOpenRecords;
  final bool sfxEnabled;
  final VoidCallback? onToggleAudio;

  @override
  Widget build(BuildContext context) {
    final continueLabel =
        'Continuar Run (Sala ${savedRunRoomIndex ?? 1}/$totalRooms)';

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          radius: 0.95,
          colors: [
            GameConstants.inkBlack.withValues(alpha: 0.38),
            GameConstants.inkBlack.withValues(alpha: 0.84),
          ],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
                decoration: BoxDecoration(
                  color: GameConstants.uiLacquer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: GameConstants.imperialGold,
                    width: 2.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _TrigramDecor('☰', GameConstants.imperialGold),
                        SizedBox(width: 12),
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: CustomPaint(painter: _TaegeukEmblemPainter()),
                        ),
                        SizedBox(width: 12),
                        _TrigramDecor('☵', Color(0xFF4C96FF)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'TAEGEUK STRIKE',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: GameConstants.dobokWhite,
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 3.0,
                          shadows: [
                            Shadow(
                              color: GameConstants.taegeukCrimson,
                              offset: Offset(0, 2),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '☲',
                            style: TextStyle(
                              color: GameConstants.taegeukCrimson,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Roguelite de Taekwondo · Dojang',
                            maxLines: 1,
                            style: TextStyle(
                              color: GameConstants.imperialGold,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            '☷',
                            style: TextStyle(
                              color: Color(0xFF4CD4B0),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (hasSavedRun) ...[
                      SizedBox(
                        width: double.infinity,
                        child: _LacquerButton(
                          key: const Key('btn_continue_run'),
                          label: continueLabel,
                          icon: Icons.play_arrow_rounded,
                          background: GameConstants.taegeukCrimson,
                          border: GameConstants.imperialGold,
                          onTap: onContinueRun,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _LacquerButton(
                              key: const Key('btn_enter_dojang'),
                              label: 'Entrar no Dojang',
                              icon: Icons.sports_martial_arts_rounded,
                              background: const Color(0xFF1E2940),
                              border: const Color(0xFF4C96FF),
                              onTap: onEnterDojang,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _LacquerButton(
                              key: const Key('btn_abandon_run'),
                              label: 'Abandonar Run',
                              icon: Icons.delete_outline_rounded,
                              background: const Color(0xFF28181D),
                              border: GameConstants.taegeukCrimson.withValues(
                                alpha: 0.8,
                              ),
                              onTap: onAbandonRun,
                              compact: true,
                            ),
                          ),
                        ],
                      ),
                    ] else
                      SizedBox(
                        width: double.infinity,
                        child: _LacquerButton(
                          key: const Key('btn_enter_dojang'),
                          label: 'Entrar no Dojang',
                          icon: Icons.sports_martial_arts_rounded,
                          background: GameConstants.taegeukCrimson,
                          border: GameConstants.imperialGold,
                          onTap: onEnterDojang,
                        ),
                      ),
                    if (onOpenRecords != null || onToggleAudio != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (onOpenRecords != null)
                            _SubtleChipButton(
                              icon: Icons.emoji_events_rounded,
                              label: 'Recordes',
                              onTap: onOpenRecords!,
                            ),
                          if (onOpenRecords != null && onToggleAudio != null)
                            const SizedBox(width: 10),
                          if (onToggleAudio != null)
                            _SubtleChipButton(
                              icon: sfxEnabled
                                  ? Icons.volume_up_rounded
                                  : Icons.volume_off_rounded,
                              label: sfxEnabled ? 'Áudio Ativo' : 'Silencioso',
                              onTap: onToggleAudio!,
                            ),
                        ],
                      ),
                    ],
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

class _TrigramDecor extends StatelessWidget {
  const _TrigramDecor(this.symbol, this.color);

  final String symbol;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      symbol,
      style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w800),
    );
  }
}

class _LacquerButton extends StatelessWidget {
  const _LacquerButton({
    super.key,
    required this.label,
    required this.icon,
    required this.background,
    required this.border,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color border;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 14,
            vertical: compact ? 10 : 11,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: 1.8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: GameConstants.dobokWhite),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: GameConstants.dobokWhite,
                    fontSize: compact ? 12 : 13.5,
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

class _SubtleChipButton extends StatelessWidget {
  const _SubtleChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0x66141824),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: GameConstants.dobokWhite.withValues(alpha: 0.28),
              width: 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: GameConstants.imperialGold),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  color: GameConstants.dobokWhite,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaegeukEmblemPainter extends CustomPainter {
  const _TaegeukEmblemPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 2.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Top crimson semicircle + bottom royal-blue semicircle.
    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      true,
      Paint()..color = GameConstants.taegeukCrimson,
    );
    canvas.drawArc(
      rect,
      0,
      math.pi,
      true,
      Paint()..color = GameConstants.royalBlue,
    );

    // S-curve swirls.
    canvas.drawCircle(
      Offset(center.dx - radius / 2, center.dy),
      radius / 2,
      Paint()..color = GameConstants.taegeukCrimson,
    );
    canvas.drawCircle(
      Offset(center.dx + radius / 2, center.dy),
      radius / 2,
      Paint()..color = GameConstants.royalBlue,
    );

    // Crisp gold rim so the emblem pops cleanly on ink lacquer.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = GameConstants.imperialGold,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
