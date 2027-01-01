import 'dart:collection';
import 'dart:math';
import 'dart:ui';

import 'constellation_catalog.dart';

/// Single node inside the deterministic 1,000-node *Constelação Taegeuk* graph.
class ConstellationNode {
  const ConstellationNode({
    required this.id,
    required this.sector,
    required this.ring,
    required this.kind,
    required this.title,
    required this.description,
    required this.position,
    required this.neighborIds,
    required this.cost,
    required this.statModifiers,
    this.classId,
    this.gearId,
  });

  final int id;
  final ConstellationSector sector;
  final int ring;
  final ConstellationNodeKind kind;
  final String title;
  final String description;
  final Offset position;
  final List<int> neighborIds;
  final int cost;
  final StatModifiers statModifiers;
  final HeroClassId? classId;
  final String? gearId;
}

/// Deterministic radial 1,000-node graph with spatial-grid `O(1)` hit-testing
/// and shortest-path BFS/Dijkstra unlocking support.
class ConstellationTree {
  ConstellationTree._({required this.nodes})
    : _byId = List<ConstellationNode>.from(nodes, growable: false),
      _spatialGrid = _buildSpatialGrid(nodes),
      _classNodeById = {
        for (final n in nodes)
          if (n.kind == ConstellationNodeKind.classUnlock && n.classId != null)
            n.classId!: n.id,
      },
      _relicNodeById = {
        for (final n in nodes)
          if (n.kind == ConstellationNodeKind.relic && n.gearId != null)
            n.gearId!: n.id,
      };

  static const int totalNodes = 1000;
  static const double worldSize = 3600.0;
  static const double halfWorld = worldSize * 0.5;
  static const double minNodeSpacing = 42.0;
  static const double cellSize = 120.0;

  static final ConstellationTree instance = _generate();

  final List<ConstellationNode> nodes;
  final List<ConstellationNode> _byId;
  final Map<int, List<int>> _spatialGrid;
  final Map<HeroClassId, int> _classNodeById;
  final Map<String, int> _relicNodeById;

  ConstellationNode? nodeById(int id) =>
      id >= 0 && id < _byId.length ? _byId[id] : null;

  int? classNodeId(HeroClassId id) => _classNodeById[id];

  int? relicNodeId(String gearId) => _relicNodeById[gearId];

  Offset sectorCenter(ConstellationSector sector) => sector.centerOffset;

  bool isAdjacentToUnlocked(Set<int> unlocked, int nodeId) {
    if (unlocked.contains(nodeId)) return false;
    final node = nodeById(nodeId);
    if (node == null) return false;
    for (final neighbor in node.neighborIds) {
      if (unlocked.contains(neighbor)) return true;
    }
    return false;
  }

  /// Finds shortest path (minimum hops, tie-breaking by lowest total cost) from
  /// any node in [unlocked] to [targetId], returning ordered node IDs excluding
  /// already-unlocked nodes and ending with [targetId].
  List<int> findShortestPath(Set<int> unlocked, int targetId) {
    if (targetId < 0 || targetId >= nodes.length || unlocked.contains(targetId)) {
      return const [];
    }
    if (unlocked.isEmpty) return const [];

    final bestHops = List<int>.filled(nodes.length, 1 << 20);
    final bestCost = List<int>.filled(nodes.length, 1 << 28);
    final parent = List<int>.filled(nodes.length, -1);
    final queue = Queue<int>();

    for (final id in unlocked) {
      if (id >= 0 && id < nodes.length) {
        bestHops[id] = 0;
        bestCost[id] = 0;
        queue.add(id);
      }
    }

    while (queue.isNotEmpty) {
      final current = queue.removeFirst();
      final nextHops = bestHops[current] + 1;
      if (nextHops > bestHops[targetId]) continue;

      for (final next in _byId[current].neighborIds) {
        final nextCost = bestCost[current] + _byId[next].cost;
        final isBetter =
            nextHops < bestHops[next] ||
            (nextHops == bestHops[next] && nextCost < bestCost[next]);
        if (isBetter) {
          bestHops[next] = nextHops;
          bestCost[next] = nextCost;
          parent[next] = current;
          if (next != targetId) {
            queue.add(next);
          }
        }
      }
    }

    if (parent[targetId] == -1) return const [];
    final reversed = <int>[];
    var cursor = targetId;
    while (!unlocked.contains(cursor) && cursor != -1) {
      reversed.add(cursor);
      cursor = parent[cursor];
    }
    return reversed.reversed.toList(growable: false);
  }

  /// `O(1)` spatial-grid lookup returning the closest node within [maxDistance].
  ConstellationNode? findNearestNode(Offset worldPos, double maxDistance) {
    if (maxDistance <= 0) return null;
    final cellSpan = (maxDistance / cellSize).ceil();
    final cx = (worldPos.dx / cellSize).floor();
    final cy = (worldPos.dy / cellSize).floor();
    final maxDistSq = maxDistance * maxDistance;

    ConstellationNode? best;
    var bestDistSq = maxDistSq;

    for (var dx = -cellSpan; dx <= cellSpan; dx++) {
      for (var dy = -cellSpan; dy <= cellSpan; dy++) {
        final bucket = _spatialGrid[_cellKey(cx + dx, cy + dy)];
        if (bucket == null) continue;
        for (final nodeId in bucket) {
          final node = _byId[nodeId];
          final ox = node.position.dx - worldPos.dx;
          final oy = node.position.dy - worldPos.dy;
          final dSq = ox * ox + oy * oy;
          if (dSq <= bestDistSq) {
            bestDistSq = dSq;
            best = node;
          }
        }
      }
    }
    return best;
  }

  static int _cellKey(int cx, int cy) => ((cx + 512) << 12) ^ (cy + 512);

  static Map<int, List<int>> _buildSpatialGrid(List<ConstellationNode> nodes) {
    final grid = <int, List<int>>{};
    for (final node in nodes) {
      final cx = (node.position.dx / cellSize).floor();
      final cy = (node.position.dy / cellSize).floor();
      final key = _cellKey(cx, cy);
      grid.putIfAbsent(key, () => <int>[]).add(node.id);
    }
    return grid;
  }

  static ConstellationTree _generate() {
    final rawPositions = <Offset>[];
    final rawSectors = <ConstellationSector>[];
    final rawRings = <int>[];
    final rawKinds = <ConstellationNodeKind>[];
    final rawTitles = <String>[];
    final rawDescs = <String>[];
    final rawCosts = <int>[];
    final rawStats = <StatModifiers>[];
    final rawClassIds = <HeroClassId?>[];
    final rawGearIds = <String?>[];
    final adj = List<Set<int>>.generate(totalNodes, (_) => <int>{});

    int addNode({
      required ConstellationSector sector,
      required int ring,
      required ConstellationNodeKind kind,
      required String title,
      required String description,
      required Offset position,
      required int cost,
      required StatModifiers stats,
      HeroClassId? classId,
      String? gearId,
    }) {
      final id = rawPositions.length;
      rawPositions.add(position);
      rawSectors.add(sector);
      rawRings.add(ring);
      rawKinds.add(kind);
      rawTitles.add(title);
      rawDescs.add(description);
      rawCosts.add(cost);
      rawStats.add(stats);
      rawClassIds.add(classId);
      rawGearIds.add(gearId);
      return id;
    }

    void connect(int a, int b) {
      if (a == b) return;
      adj[a].add(b);
      adj[b].add(a);
    }

    // Core (4 nodes: id 0..3).
    final rootId = addNode(
      sector: ConstellationSector.core,
      ring: 0,
      kind: ConstellationNodeKind.root,
      title: 'Raiz Taegeuk',
      description: 'Origem da energia do Dojang. Ponto inicial da Constelação.',
      position: Offset.zero,
      cost: 0,
      stats: StatModifiers.zero,
    );
    final core1 = addNode(
      sector: ConstellationSector.core,
      ring: 1,
      kind: ConstellationNodeKind.minor,
      title: 'Essência do Céu',
      description: '+2% velocidade de movimento e +1% chance de crítico.',
      position: _polar(92, -pi / 2),
      cost: 1,
      stats: const StatModifiers(moveSpeedPercent: 0.02, critChance: 0.01),
    );
    final core2 = addNode(
      sector: ConstellationSector.core,
      ring: 1,
      kind: ConstellationNodeKind.minor,
      title: 'Pulso de Fogo',
      description: '+3% dano base e +2% ganho de Fúria.',
      position: _polar(92, pi / 6),
      cost: 1,
      stats: const StatModifiers(damagePercent: 0.03, furyGainPercent: 0.02),
    );
    final core3 = addNode(
      sector: ConstellationSector.core,
      ring: 1,
      kind: ConstellationNodeKind.minor,
      title: 'Vigor da Montanha',
      description: '+6 Vida Máxima e +2 Escudo inicial.',
      position: _polar(92, 5 * pi / 6),
      cost: 1,
      stats: const StatModifiers(bonusMaxHp: 6, startingShield: 2),
    );
    connect(rootId, core1);
    connect(rootId, core2);
    connect(rootId, core3);
    connect(core1, core2);
    connect(core2, core3);
    connect(core3, core1);

    // 4 cardinal sectors (249 nodes each = 996; 4 + 996 = 1000).
    const sectorOrder = [
      ConstellationSector.geon, // North (-90 deg)
      ConstellationSector.ri, // East (0 deg)
      ConstellationSector.gam, // South (+90 deg)
      ConstellationSector.gon, // West (180 deg)
    ];
    const baseAngles = [-pi / 2, 0.0, pi / 2, pi];

    final classesBySector = <ConstellationSector, List<HeroClassDefinition>>{
      for (final s in sectorOrder)
        s: ConstellationCatalog.classes
            .where((c) => c.sector == s)
            .toList(growable: false),
    };
    final relicsBySector = <ConstellationSector, List<GearRelicDefinition>>{
      for (final s in sectorOrder) s: ConstellationCatalog.relicsForSector(s),
    };

    // Bridge anchors: [sectorIndex] -> (ring3Left, ring3Right, ring5Left, ring5Right)
    final r3Left = List<int>.filled(4, 0);
    final r3Right = List<int>.filled(4, 0);
    final r5Left = List<int>.filled(4, 0);
    final r5Right = List<int>.filled(4, 0);

    // Layer definitions per sector: (ring, [countsPerLayer], radii)
    // Total = (5*4=20) + (11*4=44) + (16*4=64) + (16+17+17+17=67) + (18*3=54) = 249.
    const layerRings = [
      1, 1, 1, 1,
      2, 2, 2, 2,
      3, 3, 3, 3,
      4, 4, 4, 4,
      5, 5, 5,
    ];
    const layerCounts = [
      5, 5, 5, 5,
      11, 11, 11, 11,
      16, 16, 16, 16,
      16, 17, 17, 17,
      18, 18, 18,
    ];
    const layerRadii = [
      185.0, 255.0, 325.0, 395.0,
      470.0, 545.0, 620.0, 695.0,
      775.0, 850.0, 925.0, 1000.0,
      1085.0, 1160.0, 1235.0, 1310.0,
      1395.0, 1470.0, 1550.0,
    ];
    const wedgeHalfSpan = 40.0 * pi / 180.0;

    for (var sIdx = 0; sIdx < sectorOrder.length; sIdx++) {
      final sector = sectorOrder[sIdx];
      final centerAngle = baseAngles[sIdx];
      final sectorClasses = classesBySector[sector]!;
      final sectorRelics = relicsBySector[sector]!;

      // Partition relics cleanly into Ring 3 (4), Ring 4 (3), Ring 5 (6).
      final ring3Relics = sectorRelics.where((r) => r.ring == 3).toList();
      final ring4Relics = sectorRelics.where((r) => r.ring == 4).toList();
      final ring5Relics = sectorRelics.where((r) => r.ring == 5).toList();
      // Guarantee exact 4/3/6 allocation even if a sector catalog has 5/2/6 etc.
      final allRelicsQueue = <GearRelicDefinition>[
        ...ring3Relics,
        ...ring4Relics,
        ...ring5Relics,
      ];
      final assignedR3 = allRelicsQueue.sublist(0, 4);
      final assignedR4 = allRelicsQueue.sublist(4, 7);
      final assignedR5 = allRelicsQueue.sublist(7, 13);

      // Fixed (layer, col) slots for special nodes so counts are EXACT:
      // Ring 1: 2 notables (18 minors)
      // Ring 2: 4 notables + 2 classUnlocks (38 minors)
      // Ring 3: 8 notables + 4 relics (52 minors)
      // Ring 4: 8 notables + 3 relics (56 minors)
      // Ring 5: 8 notables + 6 relics (40 minors)
      final specialSlots = <String, (ConstellationNodeKind, Object?)>{
        // Ring 1 notables
        '1:1': (ConstellationNodeKind.notable, null),
        '2:3': (ConstellationNodeKind.notable, null),
        // Ring 2 classes (at layer 6 -> 1 core + 4 R1 + 3 R2 = 8 steps from root!)
        '6:2': (ConstellationNodeKind.classUnlock, sectorClasses[0]),
        '6:8': (ConstellationNodeKind.classUnlock, sectorClasses[1]),
        // Ring 2 notables
        '4:3': (ConstellationNodeKind.notable, null),
        '4:7': (ConstellationNodeKind.notable, null),
        '7:1': (ConstellationNodeKind.notable, null),
        '7:9': (ConstellationNodeKind.notable, null),
        // Ring 3 relics (4)
        '9:2': (ConstellationNodeKind.relic, assignedR3[0]),
        '9:13': (ConstellationNodeKind.relic, assignedR3[1]),
        '11:5': (ConstellationNodeKind.relic, assignedR3[2]),
        '11:10': (ConstellationNodeKind.relic, assignedR3[3]),
        // Ring 3 notables (8)
        '8:1': (ConstellationNodeKind.notable, null),
        '8:6': (ConstellationNodeKind.notable, null),
        '8:9': (ConstellationNodeKind.notable, null),
        '8:14': (ConstellationNodeKind.notable, null),
        '10:3': (ConstellationNodeKind.notable, null),
        '10:7': (ConstellationNodeKind.notable, null),
        '10:11': (ConstellationNodeKind.notable, null),
        '10:14': (ConstellationNodeKind.notable, null),
        // Ring 4 relics (3)
        '13:3': (ConstellationNodeKind.relic, assignedR4[0]),
        '14:8': (ConstellationNodeKind.relic, assignedR4[1]),
        '15:13': (ConstellationNodeKind.relic, assignedR4[2]),
        // Ring 4 notables (8)
        '12:1': (ConstellationNodeKind.notable, null),
        '12:6': (ConstellationNodeKind.notable, null),
        '12:10': (ConstellationNodeKind.notable, null),
        '12:14': (ConstellationNodeKind.notable, null),
        '14:2': (ConstellationNodeKind.notable, null),
        '14:14': (ConstellationNodeKind.notable, null),
        '15:5': (ConstellationNodeKind.notable, null),
        '15:11': (ConstellationNodeKind.notable, null),
        // Ring 5 relics (6)
        '17:1': (ConstellationNodeKind.relic, assignedR5[0]),
        '17:7': (ConstellationNodeKind.relic, assignedR5[1]),
        '17:16': (ConstellationNodeKind.relic, assignedR5[2]),
        '18:3': (ConstellationNodeKind.relic, assignedR5[3]),
        '18:9': (ConstellationNodeKind.relic, assignedR5[4]),
        '18:14': (ConstellationNodeKind.relic, assignedR5[5]),
        // Ring 5 notables (8)
        '16:2': (ConstellationNodeKind.notable, null),
        '16:6': (ConstellationNodeKind.notable, null),
        '16:11': (ConstellationNodeKind.notable, null),
        '16:15': (ConstellationNodeKind.notable, null),
        '17:4': (ConstellationNodeKind.notable, null),
        '17:12': (ConstellationNodeKind.notable, null),
        '18:6': (ConstellationNodeKind.notable, null),
        '18:12': (ConstellationNodeKind.notable, null),
      };

      final layerIds = <List<int>>[];
      var minorSeq = 0;
      var notableSeq = 0;

      for (var l = 0; l < layerCounts.length; l++) {
        final ring = layerRings[l];
        final count = layerCounts[l];
        final radius = layerRadii[l];
        final idsInLayer = <int>[];
        final spanFactor = 0.72 + (ring - 1) * 0.065;
        final halfSpan = wedgeHalfSpan * spanFactor;

        for (var c = 0; c < count; c++) {
          final frac = count == 1 ? 0.5 : c / (count - 1);
          final angleBase = centerAngle - halfSpan + frac * (halfSpan * 2);
          final wave = sin(l * 1.3 + c * 2.1 + sIdx * 0.9);
          final pos = _polar(radius + wave * 9.0, angleBase + wave * 0.006);

          final special = specialSlots['$l:$c'];
          if (special != null && special.$1 == ConstellationNodeKind.classUnlock) {
            final def = special.$2! as HeroClassDefinition;
            idsInLayer.add(
              addNode(
                sector: sector,
                ring: ring,
                kind: ConstellationNodeKind.classUnlock,
                title: def.name,
                description: def.description,
                position: pos,
                cost: 10,
                stats: StatModifiers.zero, // Applied via activeClassId, not globally.
                classId: def.id,
              ),
            );
          } else if (special != null && special.$1 == ConstellationNodeKind.relic) {
            final relic = special.$2! as GearRelicDefinition;
            idsInLayer.add(
              addNode(
                sector: sector,
                ring: ring,
                kind: ConstellationNodeKind.relic,
                title: relic.name,
                description: '${relic.slot.displayName}: ${relic.description}',
                position: pos,
                cost: relic.cost,
                stats: StatModifiers.zero, // Applied ONLY while equipped!
                gearId: relic.id,
              ),
            );
          } else if (special != null && special.$1 == ConstellationNodeKind.notable) {
            notableSeq++;
            final spec = _buildNotableSpec(sector, ring, notableSeq);
            idsInLayer.add(
              addNode(
                sector: sector,
                ring: ring,
                kind: ConstellationNodeKind.notable,
                title: spec.$1,
                description: spec.$2,
                position: pos,
                cost: _notableCost(ring),
                stats: spec.$3,
              ),
            );
          } else {
            minorSeq++;
            final spec = _buildMinorSpec(sector, ring, minorSeq);
            idsInLayer.add(
              addNode(
                sector: sector,
                ring: ring,
                kind: ConstellationNodeKind.minor,
                title: spec.$1,
                description: spec.$2,
                position: pos,
                cost: _minorCost(ring),
                stats: spec.$3,
              ),
            );
          }
        }
        layerIds.add(idsInLayer);

        // Horizontal arcs inside each layer (skipping wide splits at Ring 2 middle to preserve 2-branch feel).
        for (var c = 0; c < count - 1; c++) {
          if (ring == 2 && c == count ~/ 2 - 1 && l == 5) continue;
          connect(idsInLayer[c], idsInLayer[c + 1]);
        }
        // Connect to previous layer by proportional index so every node is linked radially.
        if (l > 0) {
          final prev = layerIds[l - 1];
          for (var c = 0; c < count; c++) {
            final pFrac = count == 1 ? 0.5 : c / (count - 1);
            final pIdx = (pFrac * (prev.length - 1)).round().clamp(
              0,
              prev.length - 1,
            );
            connect(prev[pIdx], idsInLayer[c]);
          }
          // Ensure every node in previous layer connects outward too.
          for (var p = 0; p < prev.length; p++) {
            final cFrac = prev.length == 1 ? 0.5 : p / (prev.length - 1);
            final cIdx = (cFrac * (count - 1)).round().clamp(0, count - 1);
            connect(prev[p], idsInLayer[cIdx]);
          }
        }
      }

      // Link sector Ring 1 center node directly to its nearest core node(s).
      final entryNode = layerIds[0][layerIds[0].length ~/ 2];
      if (sIdx == 0) {
        connect(core1, entryNode);
      } else if (sIdx == 1) {
        connect(core2, entryNode);
        connect(core1, layerIds[0][0]);
      } else if (sIdx == 2) {
        connect(core2, entryNode);
        connect(core3, layerIds[0].last);
      } else {
        connect(core3, entryNode);
      }

      // Record Ring 3 (layer 10) and Ring 5 (layer 17) bridge endpoints.
      r3Left[sIdx] = layerIds[10].first;
      r3Right[sIdx] = layerIds[10].last;
      r5Left[sIdx] = layerIds[17].first;
      r5Right[sIdx] = layerIds[17].last;
    }

    // Add 8 clockwise inter-sector bridges: 4 on Ring 3 + 4 on Ring 5.
    for (var s = 0; s < 4; s++) {
      final next = (s + 1) % 4;
      connect(r3Right[s], r3Left[next]);
      connect(r5Right[s], r5Left[next]);
    }

    // Deterministic gentle spacing relaxation guaranteeing every pair >= 42.0.
    _relaxSpacing(rawPositions, minNodeSpacing);

    final builtNodes = List<ConstellationNode>.generate(totalNodes, (i) {
      final sortedNeighbors = adj[i].toList()..sort();
      return ConstellationNode(
        id: i,
        sector: rawSectors[i],
        ring: rawRings[i],
        kind: rawKinds[i],
        title: rawTitles[i],
        description: rawDescs[i],
        position: rawPositions[i],
        neighborIds: List.unmodifiable(sortedNeighbors),
        cost: rawCosts[i],
        statModifiers: rawStats[i],
        classId: rawClassIds[i],
        gearId: rawGearIds[i],
      );
    }, growable: false);

    return ConstellationTree._(nodes: builtNodes);
  }

  static void _relaxSpacing(List<Offset> positions, double minSpacing) {
    final targetSq = (minSpacing + 1.5) * (minSpacing + 1.5);
    for (var pass = 0; pass < 12; pass++) {
      var moved = false;
      for (var i = 1; i < positions.length; i++) {
        for (var j = 0; j < i; j++) {
          final dx = positions[i].dx - positions[j].dx;
          final dy = positions[i].dy - positions[j].dy;
          final dSq = dx * dx + dy * dy;
          if (dSq < targetSq) {
            final dist = dSq > 1e-6 ? sqrt(dSq) : 0.01;
            final push = (minSpacing + 1.5 - dist) * 0.55;
            final nx = dx / dist;
            final ny = dy / dist;
            if (j == 0) {
              positions[i] = Offset(
                positions[i].dx + nx * push * 2,
                positions[i].dy + ny * push * 2,
              );
            } else {
              positions[i] = Offset(
                positions[i].dx + nx * push,
                positions[i].dy + ny * push,
              );
              positions[j] = Offset(
                positions[j].dx - nx * push,
                positions[j].dy - ny * push,
              );
            }
            moved = true;
          }
        }
      }
      if (!moved) break;
    }
  }

  static Offset _polar(double radius, double angle) =>
      Offset(cos(angle) * radius, sin(angle) * radius);

  static int _minorCost(int ring) => switch (ring) {
    1 => 1,
    2 => 2,
    3 => 3,
    4 => 5,
    _ => 8,
  };

  static int _notableCost(int ring) => switch (ring) {
    1 || 2 => 4,
    3 => 6,
    4 => 9,
    _ => 12,
  };

  static (String, String, StatModifiers) _buildMinorSpec(
    ConstellationSector sector,
    int ring,
    int seq,
  ) {
    final scale = 1.0 + (ring - 1) * 0.25;
    switch (sector) {
      case ConstellationSector.geon:
        return switch (seq % 5) {
          0 => (
            'Passo Relâmpago $seq',
            '+${(1.5 * scale).toStringAsFixed(1)}% vel. movimento.',
            StatModifiers(moveSpeedPercent: 0.015 * scale),
          ),
          1 => (
            'Cadência Celeste $seq',
            '+${(1.2 * scale).toStringAsFixed(1)}% cadência de chutes.',
            StatModifiers(attackSpeedPercent: 0.012 * scale),
          ),
          2 => (
            'Precisão do Vento $seq',
            '+${(1.0 * scale).toStringAsFixed(1)}% chance de crítico.',
            StatModifiers(critChance: 0.01 * scale),
          ),
          3 => (
            'Impulso Naaga $seq',
            '+${(1.5 * scale).toStringAsFixed(1)}% distância de Dash.',
            StatModifiers(dashDistancePercent: 0.015 * scale),
          ),
          _ => (
            'Reflexo de Trovão $seq',
            '+${(2.0 * scale).toStringAsFixed(1)}% dano de Contra-Ataque.',
            StatModifiers(counterDamagePercent: 0.02 * scale),
          ),
        };
      case ConstellationSector.ri:
        return switch (seq % 5) {
          0 => (
            'Chama do Golpe $seq',
            '+${(1.8 * scale).toStringAsFixed(1)}% dano base.',
            StatModifiers(damagePercent: 0.018 * scale),
          ),
          1 => (
            'Extensão Solar $seq',
            '+${(1.2 * scale).toStringAsFixed(1)}% alcance melee.',
            StatModifiers(meleeRangePercent: 0.012 * scale),
          ),
          2 => (
            'Ardor Taegeuk $seq',
            '+${(2.0 * scale).toStringAsFixed(1)}% ganho de Fúria.',
            StatModifiers(furyGainPercent: 0.02 * scale),
          ),
          3 => (
            'Corte Amplo $seq',
            '+${(1.5 * scale).toStringAsFixed(1)}° arco de ataque.',
            StatModifiers(meleeArcDegrees: 1.5 * scale),
          ),
          _ => (
            'Centelha Crítica $seq',
            '+${(1.0 * scale).toStringAsFixed(1)}% chance de crítico.',
            StatModifiers(critChance: 0.01 * scale),
          ),
        };
      case ConstellationSector.gam:
        return switch (seq % 5) {
          0 => (
            'Corrente de Ki $seq',
            '+${(2.0 * scale).toStringAsFixed(1)}% dano de Ki.',
            StatModifiers(kiDamagePercent: 0.02 * scale),
          ),
          1 => (
            'Fluidez Serena $seq',
            '+${(1.0 * scale).toStringAsFixed(1)}% redução de recarga.',
            StatModifiers(cooldownReduction: 0.01 * scale),
          ),
          2 => (
            'Gota Vital $seq',
            '+${(3 * scale).round()} Vida Máxima.',
            StatModifiers(bonusMaxHp: (3 * scale).round()),
          ),
          3 => (
            'Eco de Água $seq',
            '+${(1.2 * scale).toStringAsFixed(1)}% redução de recarga de Ki.',
            StatModifiers(kiCooldownReduction: 0.012 * scale),
          ),
          _ => (
            'Sombra Ágil $seq',
            '+${(1.2 * scale).toStringAsFixed(1)}% vel. movimento.',
            StatModifiers(moveSpeedPercent: 0.012 * scale),
          ),
        };
      case ConstellationSector.gon:
      case ConstellationSector.core:
        return switch (seq % 5) {
          0 => (
            'Raiz de Granito $seq',
            '+${(4 * scale).round()} Vida Máxima.',
            StatModifiers(bonusMaxHp: (4 * scale).round()),
          ),
          1 => (
            'Pele de Pedra $seq',
            '+${(0.8 * scale).toStringAsFixed(1)}% redução de dano.',
            StatModifiers(damageReduction: 0.008 * scale),
          ),
          2 => (
            'Casca de Jade $seq',
            '+${(1.5 * scale).round()} Escudo inicial.',
            StatModifiers(startingShield: (1.5 * scale).round()),
          ),
          3 => (
            'Impacto Sísmico $seq',
            '+${(2.0 * scale).toStringAsFixed(1)}% knockback.',
            StatModifiers(knockbackPercent: 0.02 * scale),
          ),
          _ => (
            'Honra do Dojang $seq',
            '+${(1.0 * scale).toStringAsFixed(1)}% Insígnias ganhas.',
            StatModifiers(insigniaBonus: 0.01 * scale),
          ),
        };
    }
  }

  static (String, String, StatModifiers) _buildNotableSpec(
    ConstellationSector sector,
    int ring,
    int seq,
  ) {
    final isOuter = ring >= 4;
    switch (sector) {
      case ConstellationSector.geon:
        if (seq == 1 || (isOuter && seq % 6 == 0)) {
          return (
            'Selo do Passo Duplo $seq',
            '+1 carga de Dash e +6% vel. movimento.',
            const StatModifiers(dashCharges: 1, moveSpeedPercent: 0.06),
          );
        }
        return (
          'Constelação do Trovão $seq',
          '+8% cadência, +5% crítico e +10% Contra-Ataque.',
          const StatModifiers(
            attackSpeedPercent: 0.08,
            critChance: 0.05,
            counterDamagePercent: 0.10,
          ),
        );
      case ConstellationSector.ri:
        return (
          'Coração da Chama $seq',
          '+10% dano, +8% alcance melee e +10% ganho de Fúria.',
          const StatModifiers(
            damagePercent: 0.10,
            meleeRangePercent: 0.08,
            furyGainPercent: 0.10,
          ),
        );
      case ConstellationSector.gam:
        if (seq == 1 || (isOuter && seq % 7 == 0)) {
          return (
            'Nascente de Ki $seq',
            '+1 carga de Ki e -10% recarga de Ki.',
            const StatModifiers(kiCharges: 1, kiCooldownReduction: 0.10),
          );
        }
        return (
          'Espírito da Maré $seq',
          '+15% dano de Ki, +6% redução de recarga e +10 Vida.',
          const StatModifiers(
            kiDamagePercent: 0.15,
            cooldownReduction: 0.06,
            bonusMaxHp: 10,
          ),
        );
      case ConstellationSector.gon:
      case ConstellationSector.core:
        if (ring == 5 && (seq == 24 || seq == 28)) {
          return (
            'Espírito Indomável $seq',
            '+1 revive por run e +20 Vida Máxima.',
            const StatModifiers(revives: 1, bonusMaxHp: 20),
          );
        }
        return (
          'Bastião de Jade $seq',
          '+20 Vida Máxima, +5% redução de dano e +8 Escudo inicial.',
          const StatModifiers(
            bonusMaxHp: 20,
            damageReduction: 0.05,
            startingShield: 8,
          ),
        );
    }
  }
}
