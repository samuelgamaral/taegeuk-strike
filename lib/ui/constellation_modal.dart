import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../game/components/arena_renderer.dart';
import '../models/belt_and_meta.dart';
import '../models/constellation_catalog.dart';
import '../models/constellation_tree.dart';
import 'hero_visual_preview.dart';

enum _ConstellationFilter { all, available, classes, weapons, armors, visuals }

class _UnlockBurst {
  _UnlockBurst({
    required this.worldPos,
    required this.color,
    required this.grand,
  });

  final Offset worldPos;
  final Color color;
  final bool grand;
  double age = 0.0;
}

/// Interactive 60 FPS *Constelação Taegeuk* skill tree rendering all 1,000 nodes
/// in a single culled `CustomPainter` with 3 LOD tiers, BFS path buying,
/// spatial-grid hit-testing, node inspector, *Aparência & Classes* drawer, and
/// 100%-refund free respec.
class ConstellationModal extends StatefulWidget {
  const ConstellationModal({
    super.key,
    required this.meta,
    this.tree,
    this.atlas,
    required this.onUnlockNode,
    required this.onUnlockPath,
    required this.onRespec,
    required this.onEquipClass,
    required this.onEquipRelic,
    required this.onClose,
  });

  final MetaProgress meta;
  final ConstellationTree? tree;
  final PixelAtlas? atlas;
  final bool Function(int nodeId) onUnlockNode;
  final bool Function(int targetNodeId) onUnlockPath;
  final VoidCallback onRespec;
  final ValueChanged<HeroClassId> onEquipClass;
  final void Function(GearSlot slot, String? relicId) onEquipRelic;
  final VoidCallback onClose;

  @override
  State<ConstellationModal> createState() => ConstellationModalState();
}

class ConstellationModalState extends State<ConstellationModal>
    with SingleTickerProviderStateMixin {
  static const double minZoom = 0.22;
  static const double maxZoom = 1.85;
  static const double initialZoom = 0.55;
  static const double _inspectorWidth = 232.0;

  late final ConstellationTree _tree;
  late final AnimationController _pulseController;

  double _zoom = initialZoom;
  Offset _pan = Offset.zero;
  double _gestureStartZoom = initialZoom;
  Offset _gestureStartFocal = Offset.zero;
  Offset _gestureStartPan = Offset.zero;

  _ConstellationFilter _filter = _ConstellationFilter.all;
  int? _selectedNodeId;
  bool _showAppearance = false;
  bool _showRespecConfirm = false;
  bool _previewKickPose = false;
  final List<_UnlockBurst> _bursts = [];
  double _lastAnimTime = 0.0;

  @override
  void initState() {
    super.initState();
    _tree = widget.tree ?? ConstellationTree.instance;
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..addListener(_tickBursts);
    _pulseController.repeat();
  }

  @override
  void dispose() {
    _pulseController.removeListener(_tickBursts);
    _pulseController.dispose();
    super.dispose();
  }

  void _tickBursts() {
    if (_bursts.isEmpty) return;
    final now = _pulseController.value * 4.0;
    var dt = now - _lastAnimTime;
    if (dt < 0 || dt > 0.25) dt = 0.016;
    _lastAnimTime = now;
    for (var i = _bursts.length - 1; i >= 0; i--) {
      _bursts[i].age += dt;
      if (_bursts[i].age >= 0.75) {
        _bursts.removeAt(i);
      }
    }
  }

  /// Centers the viewport on [nodeId] and selects it (used by sector jumps & tests).
  @visibleForTesting
  void focusNodeForTesting(int nodeId) {
    final node = _tree.nodeById(nodeId);
    if (node == null) return;
    setState(() {
      _selectedNodeId = nodeId;
      _showAppearance = false;
      _pan = -node.position * _zoom;
    });
  }

  void _jumpToSector(ConstellationSector sector) {
    final target = _tree.sectorCenter(sector);
    setState(() {
      _showAppearance = false;
      _pan = -target * _zoom;
    });
  }

  void _adjustZoom(double factor) {
    setState(() {
      final next = (_zoom * factor).clamp(minZoom, maxZoom);
      if ((next - _zoom).abs() > 1e-4) {
        _pan = _pan * (next / _zoom);
        _zoom = next;
      }
    });
  }

  void _handleTapUp(TapUpDetails details, Size canvasSize) {
    if (_showRespecConfirm) return;
    final center = Offset(canvasSize.width * 0.5, canvasSize.height * 0.5);
    final worldPos = (details.localPosition - center - _pan) / _zoom;
    final maxRadius = max(24.0 / _zoom, 22.0);
    final hit = _tree.findNearestNode(worldPos, maxRadius);
    setState(() {
      _selectedNodeId = hit?.id;
      if (hit != null) _showAppearance = false;
    });
  }

  bool _matchesFilter(ConstellationNode node, Set<int> unlocked) {
    return switch (_filter) {
      _ConstellationFilter.all => false,
      _ConstellationFilter.available =>
        !unlocked.contains(node.id) &&
            _tree.isAdjacentToUnlocked(unlocked, node.id) &&
            widget.meta.insignias >= node.cost,
      _ConstellationFilter.classes =>
        node.kind == ConstellationNodeKind.classUnlock,
      _ConstellationFilter.weapons =>
        node.kind == ConstellationNodeKind.relic &&
            ConstellationCatalog.relicById(node.gearId)?.slot ==
                GearSlot.weapon,
      _ConstellationFilter.armors =>
        node.kind == ConstellationNodeKind.relic &&
            ConstellationCatalog.relicById(node.gearId)?.slot == GearSlot.armor,
      _ConstellationFilter.visuals =>
        node.kind == ConstellationNodeKind.relic &&
            switch (ConstellationCatalog.relicById(node.gearId)?.slot) {
              GearSlot.headgear || GearSlot.back || GearSlot.aura => true,
              _ => false,
            },
    };
  }

  void _triggerNodeBurst(ConstellationNode node) {
    final grand =
        node.kind == ConstellationNodeKind.classUnlock ||
        node.kind == ConstellationNodeKind.relic;
    _bursts.add(
      _UnlockBurst(
        worldPos: node.position,
        color: node.sector.accentColor,
        grand: grand,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meta = widget.meta;
    final unlocked = meta.unlockedNodeIds;
    final selectedNode = _selectedNodeId != null
        ? _tree.nodeById(_selectedNodeId!)
        : null;
    final bfsPath =
        selectedNode != null &&
            !unlocked.contains(selectedNode.id) &&
            !_tree.isAdjacentToUnlocked(unlocked, selectedNode.id)
        ? _tree.findShortestPath(unlocked, selectedNode.id)
        : const <int>[];
    final inspectorVisible = selectedNode != null && !_showAppearance;

    return ColoredBox(
      color: const Color(0xF50B0F1A),
      child: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildTopBar(meta),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final canvasSize = Size(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      return Stack(
                        children: [
                          GestureDetector(
                            key: const Key('constellation_canvas'),
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (d) => _handleTapUp(d, canvasSize),
                            onScaleStart: (d) {
                              _gestureStartZoom = _zoom;
                              _gestureStartFocal = d.localFocalPoint;
                              _gestureStartPan = _pan;
                            },
                            onScaleUpdate: (d) {
                              setState(() {
                                final nextZoom = (_gestureStartZoom * d.scale)
                                    .clamp(minZoom, maxZoom);
                                final center = Offset(
                                  canvasSize.width * 0.5,
                                  canvasSize.height * 0.5,
                                );
                                final focalWorld =
                                    (_gestureStartFocal -
                                        center -
                                        _gestureStartPan) /
                                    _gestureStartZoom;
                                _zoom = nextZoom;
                                _pan =
                                    d.localFocalPoint -
                                    center -
                                    focalWorld * _zoom;
                                final maxPan =
                                    ConstellationTree.halfWorld * _zoom;
                                _pan = Offset(
                                  _pan.dx.clamp(-maxPan, maxPan),
                                  _pan.dy.clamp(-maxPan, maxPan),
                                );
                              });
                            },
                            child: ClipRect(
                              child: AnimatedBuilder(
                                animation: _pulseController,
                                builder: (context, _) {
                                  return CustomPaint(
                                    size: canvasSize,
                                    painter: _ConstellationPainter(
                                      tree: _tree,
                                      unlocked: unlocked,
                                      selectedNodeId: _selectedNodeId,
                                      bfsPath: bfsPath,
                                      filterActive:
                                          _filter != _ConstellationFilter.all,
                                      matchesFilter: (n) =>
                                          _matchesFilter(n, unlocked),
                                      zoom: _zoom,
                                      pan: _pan,
                                      animTime: _pulseController.value * 4.0,
                                      bursts: _bursts,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),

                          // Bottom-left filter chips.
                          Positioned(
                            left: 8,
                            bottom: 8,
                            right: _showAppearance
                                ? min(304.0, canvasSize.width - 16) + 12 + 114
                                : (inspectorVisible
                                      ? _inspectorWidth + 124
                                      : 124),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _filterChip(
                                    'filter_all',
                                    'Todos',
                                    _ConstellationFilter.all,
                                  ),
                                  _filterChip(
                                    'filter_available',
                                    'Disp.',
                                    _ConstellationFilter.available,
                                  ),
                                  _filterChip(
                                    'filter_classes',
                                    'Classes',
                                    _ConstellationFilter.classes,
                                  ),
                                  _filterChip(
                                    'filter_weapons',
                                    'Armas',
                                    _ConstellationFilter.weapons,
                                  ),
                                  _filterChip(
                                    'filter_armors',
                                    'Armad.',
                                    _ConstellationFilter.armors,
                                  ),
                                  _filterChip(
                                    'filter_visuals',
                                    'Visuais',
                                    _ConstellationFilter.visuals,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Bottom-right zoom controls.
                          Positioned(
                            right: _showAppearance
                                ? min(304.0, canvasSize.width - 16) + 12
                                : (inspectorVisible
                                      ? _inspectorWidth + 12
                                      : 10),
                            bottom: 8,
                            child: _buildZoomControls(),
                          ),

                          // Right retractable node inspector.
                          if (inspectorVisible)
                            Positioned(
                              top: 8,
                              right: 8,
                              bottom: 8,
                              width: _inspectorWidth,
                              child: _buildInspector(
                                selectedNode,
                                meta,
                                bfsPath,
                              ),
                            ),

                          // Aparência & Classes drawer.
                          if (_showAppearance)
                            Positioned(
                              top: 8,
                              right: 8,
                              bottom: 8,
                              width: min(304.0, canvasSize.width - 16),
                              child: _buildAppearanceDrawer(meta),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),

            // Respec confirmation overlay.
            if (_showRespecConfirm) _buildRespecConfirmDialog(meta),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(MetaProgress meta) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: GameConstants.uiLacquer,
        border: Border(
          bottom: BorderSide(
            color: GameConstants.imperialGold.withValues(alpha: 0.45),
            width: 1.2,
          ),
        ),
      ),
      child: Row(
        children: [
          // Scrollable status & sector jumps so 800dp landscape never overflows.
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _statusPill(
                    icon: Icons.military_tech_rounded,
                    color: const Color(0xFF4CD4B0),
                    label: '${meta.insignias}',
                  ),
                  const SizedBox(width: 6),
                  _statusPill(
                    icon: Icons.auto_awesome_rounded,
                    color: GameConstants.imperialGold,
                    label: '${meta.totalUnlockedNodes}/1000',
                  ),
                  const SizedBox(width: 6),
                  _statusPill(
                    icon: Icons.workspace_premium_rounded,
                    color: meta.beltRank == BeltRank.black
                        ? GameConstants.imperialGold
                        : meta.beltRank.beltColor,
                    label: meta.beltRank.displayName,
                  ),
                  const SizedBox(width: 10),
                  _sectorBtn('btn_sector_core', ConstellationSector.core),
                  _sectorBtn('btn_sector_geon', ConstellationSector.geon),
                  _sectorBtn('btn_sector_ri', ConstellationSector.ri),
                  _sectorBtn('btn_sector_gam', ConstellationSector.gam),
                  _sectorBtn('btn_sector_gon', ConstellationSector.gon),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          _iconBarButton(
            key: const Key('btn_open_appearance'),
            icon: Icons.person_outline_rounded,
            tooltip: 'Aparência & Classes',
            color: _showAppearance
                ? GameConstants.imperialGold
                : GameConstants.dobokWhite,
            onTap: () => setState(() => _showAppearance = !_showAppearance),
          ),
          const SizedBox(width: 5),
          _iconBarButton(
            key: const Key('btn_respec_constellation'),
            icon: Icons.restart_alt_rounded,
            tooltip: 'Resetar Árvore',
            color: const Color(0xFFFFB74D),
            onTap: () => setState(() => _showRespecConfirm = true),
          ),
          const SizedBox(width: 5),
          _iconBarButton(
            key: const Key('btn_close_constellation'),
            icon: Icons.close_rounded,
            tooltip: 'Fechar',
            color: GameConstants.taegeukCrimson,
            onTap: widget.onClose,
          ),
        ],
      ),
    );
  }

  Widget _statusPill({
    required IconData icon,
    required Color color,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xCC0D1220),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.6), width: 1.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: GameConstants.dobokWhite,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectorBtn(String keyName, ConstellationSector sector) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        key: Key(keyName),
        onTap: () => _jumpToSector(sector),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xCC0D1220),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: sector.primaryColor.withValues(alpha: 0.8),
              width: 1.1,
            ),
          ),
          child: Text(
            sector.symbol,
            style: TextStyle(
              color: sector.accentColor,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }

  Widget _iconBarButton({
    required Key key,
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: const Color(0xCC0D1220),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: color.withValues(alpha: 0.75),
              width: 1.2,
            ),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }

  Widget _filterChip(String keyName, String label, _ConstellationFilter value) {
    final active = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 5),
      child: InkWell(
        key: Key(keyName),
        onTap: () => setState(() => _filter = value),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: active
                ? GameConstants.imperialGold.withValues(alpha: 0.25)
                : const Color(0xCC0D1220),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active
                  ? GameConstants.imperialGold
                  : GameConstants.dobokWhite.withValues(alpha: 0.3),
              width: 1.1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active
                  ? GameConstants.imperialGold
                  : GameConstants.dobokWhite.withValues(alpha: 0.85),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildZoomControls() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xDD0D1220),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: GameConstants.imperialGold.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            key: const Key('btn_zoom_out'),
            onTap: () => _adjustZoom(0.8),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Icon(
                Icons.remove_rounded,
                size: 15,
                color: GameConstants.dobokWhite,
              ),
            ),
          ),
          Text(
            '${(_zoom * 100).round()}%',
            style: const TextStyle(
              color: GameConstants.imperialGold,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          InkWell(
            key: const Key('btn_zoom_in'),
            onTap: () => _adjustZoom(1.25),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Icon(
                Icons.add_rounded,
                size: 15,
                color: GameConstants.dobokWhite,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInspector(
    ConstellationNode node,
    MetaProgress meta,
    List<int> bfsPath,
  ) {
    final unlocked = meta.unlockedNodeIds.contains(node.id);
    final adjacent = _tree.isAdjacentToUnlocked(meta.unlockedNodeIds, node.id);
    final pathCost = bfsPath.fold<int>(
      0,
      (sum, id) => sum + (_tree.nodeById(id)?.cost ?? 0),
    );
    final isClass = node.kind == ConstellationNodeKind.classUnlock;
    final isRelic = node.kind == ConstellationNodeKind.relic;
    final relic = isRelic ? ConstellationCatalog.relicById(node.gearId) : null;
    final previewLoadout = isClass && node.classId != null
        ? meta.loadout.copyWith(activeClassId: node.classId)
        : (relic != null
              ? meta.loadout.withSlot(relic.slot, relic.id)
              : meta.loadout);

    final isEquipped =
        (isClass && meta.loadout.activeClassId == node.classId) ||
        (relic != null && meta.loadout.relicIdFor(relic.slot) == relic.id);

    final kindLabel = switch (node.kind) {
      ConstellationNodeKind.root => 'Raiz',
      ConstellationNodeKind.minor => 'Nó Menor',
      ConstellationNodeKind.notable => 'Notável',
      ConstellationNodeKind.classUnlock => 'Classe',
      ConstellationNodeKind.relic => relic?.slot.displayName ?? 'Relíquia',
    };

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: GameConstants.uiLacquer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: node.sector.accentColor, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${node.sector.symbol} $kindLabel',
                  style: TextStyle(
                    color: node.sector.accentColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              InkWell(
                onTap: () => setState(() => _selectedNodeId = null),
                child: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: GameConstants.dobokWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            node.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: GameConstants.dobokWhite,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isClass || isRelic) ...[
                    SizedBox(
                      height: 86,
                      child: HeroVisualPreview(
                        loadout: previewLoadout,
                        beltRank: meta.beltRank,
                        scale: 2.3,
                        poseKey: isClass ? 'kick3' : 'idle',
                        atlas: widget.atlas,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    node.description,
                    style: TextStyle(
                      color: GameConstants.dobokWhite.withValues(alpha: 0.88),
                      fontSize: 10.5,
                      height: 1.3,
                    ),
                  ),
                  if (isRelic) ...[
                    const SizedBox(height: 5),
                    Text(
                      'Atributos ativos somente quando equipado.',
                      style: TextStyle(
                        color: GameConstants.imperialGold.withValues(
                          alpha: 0.9,
                        ),
                        fontSize: 9,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (unlocked && (isClass || isRelic))
            ElevatedButton(
              key: const Key('btn_equip_selected'),
              onPressed: isEquipped
                  ? null
                  : () {
                      if (isClass && node.classId != null) {
                        widget.onEquipClass(node.classId!);
                      } else if (relic != null) {
                        widget.onEquipRelic(relic.slot, relic.id);
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: GameConstants.dancheongJade,
                foregroundColor: GameConstants.dobokWhite,
                padding: const EdgeInsets.symmetric(vertical: 7),
              ),
              child: Text(
                isEquipped ? 'Equipado' : 'Equipar',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            )
          else if (unlocked)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: GameConstants.dancheongJade.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: GameConstants.dancheongJade),
              ),
              child: const Text(
                'Desbloqueado',
                style: TextStyle(
                  color: Color(0xFF4CD4B0),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            )
          else if (adjacent)
            ElevatedButton(
              key: const Key('btn_buy_node'),
              onPressed: meta.insignias >= node.cost
                  ? () {
                      if (widget.onUnlockNode(node.id)) {
                        _triggerNodeBurst(node);
                      }
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: GameConstants.imperialGold,
                foregroundColor: GameConstants.inkBlack,
                padding: const EdgeInsets.symmetric(vertical: 7),
              ),
              child: Text(
                'Desbloquear (${node.cost})',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            )
          else if (bfsPath.isNotEmpty)
            ElevatedButton(
              key: const Key('btn_buy_path'),
              onPressed: meta.insignias >= pathCost
                  ? () {
                      if (widget.onUnlockPath(node.id)) {
                        _triggerNodeBurst(node);
                      }
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: GameConstants.royalBlue,
                foregroundColor: GameConstants.dobokWhite,
                padding: const EdgeInsets.symmetric(vertical: 7),
              ),
              child: Text(
                'Comprar Caminho (${bfsPath.length} · $pathCost)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 9.8,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAppearanceDrawer(MetaProgress meta) {
    final unlockedClasses = HeroClassId.values
        .where((c) {
          if (c == HeroClassId.aprendiz) return true;
          final id = _tree.classNodeId(c);
          return id != null && meta.unlockedNodeIds.contains(id);
        })
        .toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: GameConstants.uiLacquer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GameConstants.imperialGold, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Aparência & Classes',
                  style: TextStyle(
                    color: GameConstants.imperialGold,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              InkWell(
                key: const Key('btn_close_appearance'),
                onTap: () => setState(() => _showAppearance = false),
                child: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: GameConstants.dobokWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              SizedBox(
                width: 96,
                height: 92,
                child: HeroVisualPreview(
                  loadout: meta.loadout,
                  beltRank: meta.beltRank,
                  scale: 2.5,
                  poseKey: _previewKickPose ? 'kick3' : 'idle',
                  atlas: widget.atlas,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      ConstellationCatalog.classById(meta.loadout.activeClassId)
                          .name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: GameConstants.dobokWhite,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _poseToggleBtn(
                            'Parado',
                            !_previewKickPose,
                            () {
                              setState(() => _previewKickPose = false);
                            },
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: _poseToggleBtn('Chute', _previewKickPose, () {
                            setState(() => _previewKickPose = true);
                          }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              children: [
                _slotHeader('Classe'),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final cls in unlockedClasses)
                      _selectorChip(
                        key: Key('appearance_class_${cls.name}'),
                        label: ConstellationCatalog.classById(cls).name,
                        selected: meta.loadout.activeClassId == cls,
                        onTap: () => widget.onEquipClass(cls),
                      ),
                  ],
                ),
                for (final slot in GearSlot.values) ...[
                  const SizedBox(height: 6),
                  _slotHeader(slot.displayName),
                  _buildRelicSlotChips(meta, slot),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRelicSlotChips(MetaProgress meta, GearSlot slot) {
    final unlockedRelics = ConstellationCatalog.relics
        .where((r) {
          if (r.slot != slot) return false;
          final nodeId = _tree.relicNodeId(r.id);
          return nodeId != null && meta.unlockedNodeIds.contains(nodeId);
        })
        .toList(growable: false);

    final equipped = meta.loadout.relicIdFor(slot);
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        _selectorChip(
          label: 'Padrão',
          selected: equipped == null,
          onTap: () => widget.onEquipRelic(slot, null),
        ),
        for (final relic in unlockedRelics)
          _selectorChip(
            key: Key('appearance_relic_${relic.id}'),
            label: relic.name,
            selected: equipped == relic.id,
            onTap: () => widget.onEquipRelic(slot, relic.id),
          ),
      ],
    );
  }

  Widget _slotHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Text(
        title,
        style: TextStyle(
          color: GameConstants.imperialGold.withValues(alpha: 0.9),
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _poseToggleBtn(String label, bool active, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? GameConstants.imperialGold.withValues(alpha: 0.25)
              : const Color(0x990A0D14),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: active
                ? GameConstants.imperialGold
                : GameConstants.dobokWhite.withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active
                ? GameConstants.imperialGold
                : GameConstants.dobokWhite,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _selectorChip({
    Key? key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: selected
              ? GameConstants.dancheongJade.withValues(alpha: 0.32)
              : const Color(0x990A0D14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? const Color(0xFF4CD4B0)
                : GameConstants.dobokWhite.withValues(alpha: 0.28),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? const Color(0xFF8CFFDF)
                : GameConstants.dobokWhite.withValues(alpha: 0.85),
            fontSize: 9.0,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildRespecConfirmDialog(MetaProgress meta) {
    final refund = meta.spentInsignias(tree: _tree);
    return ColoredBox(
      color: const Color(0xB8090C14),
      child: Center(
        child: Container(
          width: 310,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: GameConstants.uiLacquer,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: GameConstants.imperialGold, width: 1.8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Resetar Constelação?',
                style: TextStyle(
                  color: GameConstants.dobokWhite,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Você receberá de volta $refund Insígnias (100% de reembolso) e voltará para Aprendiz do Dojang.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: GameConstants.dobokWhite.withValues(alpha: 0.88),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          setState(() => _showRespecConfirm = false),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('btn_confirm_respec'),
                      onPressed: () {
                        setState(() {
                          _showRespecConfirm = false;
                          _selectedNodeId = null;
                        });
                        widget.onRespec();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: GameConstants.taegeukCrimson,
                        foregroundColor: GameConstants.dobokWhite,
                      ),
                      child: const Text('Confirmar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConstellationPainter extends CustomPainter {
  const _ConstellationPainter({
    required this.tree,
    required this.unlocked,
    required this.selectedNodeId,
    required this.bfsPath,
    required this.filterActive,
    required this.matchesFilter,
    required this.zoom,
    required this.pan,
    required this.animTime,
    required this.bursts,
  });

  final ConstellationTree tree;
  final Set<int> unlocked;
  final int? selectedNodeId;
  final List<int> bfsPath;
  final bool filterActive;
  final bool Function(ConstellationNode node) matchesFilter;
  final double zoom;
  final Offset pan;
  final double animTime;
  final List<_UnlockBurst> bursts;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final pulse = 0.5 + 0.5 * sin(animTime * 4.0);

    // Subtle deep-indigo starfield background.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF161D30), Color(0xFF090C14)],
          radius: 0.9,
        ).createShader(Offset.zero & size),
    );

    canvas.save();
    canvas.translate(center.dx + pan.dx, center.dy + pan.dy);
    canvas.scale(zoom, zoom);

    final halfW = (size.width * 0.5) / zoom + 96.0;
    final halfH = (size.height * 0.5) / zoom + 96.0;
    final centerWorld = -pan / zoom;
    final minX = centerWorld.dx - halfW;
    final maxX = centerWorld.dx + halfW;
    final minY = centerWorld.dy - halfH;
    final maxY = centerWorld.dy + halfH;

    // Sector ambient nebula halos.
    for (final sector in ConstellationSector.values) {
      if (sector == ConstellationSector.core) continue;
      canvas.drawCircle(
        sector.centerOffset,
        520,
        Paint()..color = sector.primaryColor.withValues(alpha: 0.045),
      );
    }

    final pathSet = bfsPath.toSet();
    final isMacroLod = zoom < 0.42;
    final isDetailLod = zoom >= 0.90;

    final lockedEdgePaint = Paint()
      ..color = const Color(0xFF394661).withValues(alpha: 0.45)
      ..strokeWidth = isMacroLod ? 2.4 : 1.5;
    final unlockedEdgePaint = Paint()
      ..color = GameConstants.imperialGold.withValues(alpha: 0.78)
      ..strokeWidth = isMacroLod ? 3.4 : 2.6;
    final pathEdgePaint = Paint()
      ..color = GameConstants.imperialGold.withValues(
        alpha: 0.65 + 0.35 * pulse,
      )
      ..strokeWidth = 4.2;

    // 1. Viewport-culled edges.
    for (final node in tree.nodes) {
      final np = node.position;
      final nInView =
          np.dx >= minX && np.dx <= maxX && np.dy >= minY && np.dy <= maxY;
      for (final neighborId in node.neighborIds) {
        if (neighborId < node.id) continue;
        final other = tree.nodeById(neighborId);
        if (other == null) continue;
        final op = other.position;
        final oInView =
            op.dx >= minX && op.dx <= maxX && op.dy >= minY && op.dy <= maxY;
        if (!nInView && !oInView) continue;

        final onPath =
            (pathSet.contains(node.id) || unlocked.contains(node.id)) &&
            (pathSet.contains(other.id) || unlocked.contains(other.id)) &&
            (pathSet.contains(node.id) || pathSet.contains(other.id));
        if (onPath) {
          canvas.drawLine(np, op, pathEdgePaint);
        } else if (unlocked.contains(node.id) && unlocked.contains(other.id)) {
          canvas.drawLine(np, op, unlockedEdgePaint);
        } else {
          canvas.drawLine(np, op, lockedEdgePaint);
        }
      }
    }

    // 2. Viewport-culled nodes (3 LOD tiers).
    for (final node in tree.nodes) {
      final p = node.position;
      if (p.dx < minX || p.dx > maxX || p.dy < minY || p.dy > maxY) continue;

      final isUnlocked = unlocked.contains(node.id);
      final isSelected = selectedNodeId == node.id;
      final inPath = pathSet.contains(node.id);
      final isMatch = filterActive && matchesFilter(node);
      final isAvailable =
          !isUnlocked && tree.isAdjacentToUnlocked(unlocked, node.id);

      final baseR = switch (node.kind) {
        ConstellationNodeKind.root => 16.0,
        ConstellationNodeKind.classUnlock => 15.0,
        ConstellationNodeKind.relic => 11.5,
        ConstellationNodeKind.notable => 9.5,
        ConstellationNodeKind.minor => 6.8,
      };
      final radius = isMacroLod ? max(baseR, 8.5) : baseR;

      // Halo glow for special/unlocked/filtered/selected nodes.
      if (!isMacroLod ||
          isSelected ||
          isMatch ||
          inPath ||
          node.kind == ConstellationNodeKind.classUnlock) {
        if (isSelected || inPath || isMatch) {
          canvas.drawCircle(
            p,
            radius + 5.5 + 3.0 * pulse,
            Paint()
              ..color =
                  (isSelected
                          ? Colors.white
                          : (inPath
                                ? GameConstants.imperialGold
                                : node.sector.accentColor))
                      .withValues(alpha: 0.28 + 0.22 * pulse),
          );
        } else if (isUnlocked) {
          canvas.drawCircle(
            p,
            radius + 3.5,
            Paint()..color = node.sector.accentColor.withValues(alpha: 0.22),
          );
        }
      }

      // Node fill.
      final fillColor = isUnlocked
          ? node.sector.accentColor
          : (inPath
                ? GameConstants.imperialGold.withValues(alpha: 0.72)
                : (isAvailable
                      ? node.sector.primaryColor.withValues(alpha: 0.78)
                      : const Color(0xFF1A2233)));
      canvas.drawCircle(p, radius, Paint()..color = fillColor);

      // Dim non-matching nodes when a filter is active.
      if (filterActive && !isMatch && !isSelected) {
        canvas.drawCircle(
          p,
          radius + 1.0,
          Paint()..color = const Color(0xB0090C14),
        );
      }

      // Rim border.
      final rimColor = isSelected
          ? Colors.white
          : (isUnlocked
                ? GameConstants.imperialGold
                : (isAvailable
                      ? node.sector.accentColor
                      : node.sector.primaryColor.withValues(alpha: 0.55)));
      canvas.drawCircle(
        p,
        radius,
        Paint()
          ..color = rimColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected
              ? 3.0
              : (node.kind == ConstellationNodeKind.classUnlock ? 2.4 : 1.4),
      );

      // Detail LOD: paint compact cost or marker glyph inside special nodes.
      if (isDetailLod &&
          (node.kind != ConstellationNodeKind.minor || isSelected)) {
        final label = node.kind == ConstellationNodeKind.classUnlock
            ? '★'
            : (node.kind == ConstellationNodeKind.relic ? '◆' : '${node.cost}');
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: isUnlocked
                  ? GameConstants.inkBlack
                  : GameConstants.dobokWhite,
              fontSize: node.kind == ConstellationNodeKind.minor ? 7.5 : 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(p.dx - tp.width * 0.5, p.dy - tp.height * 0.5));
      }
    }

    // 3. Unlock burst particles.
    for (final burst in bursts) {
      final t = (burst.age / 0.75).clamp(0.0, 1.0);
      final maxR = burst.grand ? 76.0 : 38.0;
      canvas.drawCircle(
        burst.worldPos,
        t * maxR,
        Paint()
          ..color = burst.color.withValues(alpha: (1.0 - t) * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (burst.grand ? 4.0 : 2.5) * (1.0 - t),
      );
      final count = burst.grand ? 14 : 7;
      for (var i = 0; i < count; i++) {
        final a = i * (2 * pi / count);
        final dist = t * maxR * 0.9;
        canvas.drawCircle(
          burst.worldPos + Offset(cos(a) * dist, sin(a) * dist),
          (burst.grand ? 4.0 : 2.5) * (1.0 - t),
          Paint()
            ..color = GameConstants.imperialGold.withValues(alpha: 1.0 - t),
        );
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ConstellationPainter oldDelegate) {
    return oldDelegate.zoom != zoom ||
        oldDelegate.pan != pan ||
        oldDelegate.selectedNodeId != selectedNodeId ||
        oldDelegate.animTime != animTime ||
        oldDelegate.unlocked.length != unlocked.length ||
        oldDelegate.bfsPath.length != bfsPath.length ||
        oldDelegate.filterActive != filterActive ||
        oldDelegate.bursts.length != bursts.length;
  }
}
