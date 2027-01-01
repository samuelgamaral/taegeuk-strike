import 'dart:collection';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:taegeuk_strike/models/constellation_catalog.dart';
import 'package:taegeuk_strike/models/constellation_tree.dart';

void main() {
  group('ConstellationCatalog', () {
    test('has aprendiz + 8 unlockable classes and 52 unique relics (13 per sector)', () {
      expect(ConstellationCatalog.classes.length, 9);
      expect(
        ConstellationCatalog.classes
            .where((c) => c.id != HeroClassId.aprendiz)
            .length,
        8,
      );

      expect(ConstellationCatalog.relics.length, 52);
      final relicIds = ConstellationCatalog.relics.map((r) => r.id).toSet();
      expect(relicIds.length, 52);

      final weapons = ConstellationCatalog.relics
          .where((r) => r.slot == GearSlot.weapon)
          .toList();
      final armors = ConstellationCatalog.relics
          .where((r) => r.slot == GearSlot.armor)
          .toList();
      final headgear = ConstellationCatalog.relics
          .where((r) => r.slot == GearSlot.headgear)
          .toList();
      final back = ConstellationCatalog.relics
          .where((r) => r.slot == GearSlot.back)
          .toList();
      final auras = ConstellationCatalog.relics
          .where((r) => r.slot == GearSlot.aura)
          .toList();

      expect(weapons.length, 16);
      expect(armors.length, 16);
      expect(headgear.length, 6);
      expect(back.length, 6);
      expect(auras.length, 8);

      for (final sector in [
        ConstellationSector.geon,
        ConstellationSector.ri,
        ConstellationSector.gam,
        ConstellationSector.gon,
      ]) {
        expect(ConstellationCatalog.relicsForSector(sector).length, 13);
        expect(
          ConstellationCatalog.relicsForSector(sector)
              .where((r) => r.slot == GearSlot.weapon)
              .length,
          4,
        );
        expect(
          ConstellationCatalog.relicsForSector(sector)
              .where((r) => r.slot == GearSlot.armor)
              .length,
          4,
        );
        expect(
          ConstellationCatalog.relicsForSector(sector)
              .where((r) => r.slot == GearSlot.aura)
              .length,
          2,
        );
      }

      // 16 Relic weapon names must have zero collision with 8 Class base weapon names.
      final classBaseNames = ConstellationCatalog.classes
          .where((c) => c.id != HeroClassId.aprendiz)
          .map((c) => c.baseWeaponName)
          .toSet();
      final relicWeaponNames = weapons.map((w) => w.name).toSet();
      expect(classBaseNames.length, 8);
      expect(relicWeaponNames.length, 16);
      expect(<String>{...classBaseNames, ...relicWeaponNames}.length, 24);
    });
  });

  group('ConstellationTree invariants', () {
    final tree = ConstellationTree.instance;

    test('contains exactly 1000 contiguous nodes matching sector and kind totals', () {
      expect(tree.nodes.length, 1000);
      for (var i = 0; i < 1000; i++) {
        expect(tree.nodes[i].id, i);
        expect(tree.nodeById(i)?.id, i);
      }

      final root = tree.nodeById(0)!;
      expect(root.kind, ConstellationNodeKind.root);
      expect(root.cost, 0);
      expect(root.position, Offset.zero);
      expect(root.sector, ConstellationSector.core);

      int countKind(ConstellationNodeKind kind) =>
          tree.nodes.where((n) => n.kind == kind).length;
      int countSector(ConstellationSector sector) =>
          tree.nodes.where((n) => n.sector == sector).length;

      expect(countKind(ConstellationNodeKind.root), 1);
      expect(countKind(ConstellationNodeKind.minor), 819);
      expect(countKind(ConstellationNodeKind.notable), 120);
      expect(countKind(ConstellationNodeKind.classUnlock), 8);
      expect(countKind(ConstellationNodeKind.relic), 52);

      expect(countSector(ConstellationSector.core), 4);
      expect(countSector(ConstellationSector.geon), 249);
      expect(countSector(ConstellationSector.ri), 249);
      expect(countSector(ConstellationSector.gam), 249);
      expect(countSector(ConstellationSector.gon), 249);
    });

    test('has symmetric undirected edges, full BFS connectivity, and 8 inter-sector bridges', () {
      for (final node in tree.nodes) {
        expect(node.neighborIds, isNotEmpty);
        expect(node.neighborIds.contains(node.id), isFalse);
        expect(node.neighborIds.toSet().length, node.neighborIds.length);
        for (final neighborId in node.neighborIds) {
          final neighbor = tree.nodeById(neighborId);
          expect(neighbor, isNotNull);
          expect(neighbor!.neighborIds.contains(node.id), isTrue);
        }
      }

      // BFS connectivity from root 0.
      final visited = <int>{0};
      final queue = Queue<int>()..add(0);
      while (queue.isNotEmpty) {
        final current = queue.removeFirst();
        for (final next in tree.nodeById(current)!.neighborIds) {
          if (visited.add(next)) {
            queue.add(next);
          }
        }
      }
      expect(visited.length, 1000);

      // Count inter-sector bridges (excluding core links).
      final bridgePairs = <String, int>{};
      for (final node in tree.nodes) {
        if (node.sector == ConstellationSector.core) continue;
        for (final neighborId in node.neighborIds) {
          if (neighborId <= node.id) continue;
          final other = tree.nodeById(neighborId)!;
          if (other.sector == ConstellationSector.core) continue;
          if (other.sector != node.sector) {
            final names = [node.sector.name, other.sector.name]..sort();
            final key = '${names[0]}-${names[1]}';
            bridgePairs[key] = (bridgePairs[key] ?? 0) + 1;
          }
        }
      }
      expect(bridgePairs['geon-ri'], greaterThanOrEqualTo(2));
      expect(bridgePairs['gam-ri'], greaterThanOrEqualTo(2));
      expect(bridgePairs['gam-gon'], greaterThanOrEqualTo(2));
      expect(bridgePairs['geon-gon'], greaterThanOrEqualTo(2));
      expect(bridgePairs.values.fold<int>(0, (a, b) => a + b), 8);
    });

    test('maintains minimum Euclidean spacing >= 42.0 between all node pairs', () {
      var minDist = double.infinity;
      for (var i = 0; i < tree.nodes.length; i++) {
        final a = tree.nodes[i].position;
        for (var j = i + 1; j < tree.nodes.length; j++) {
          final b = tree.nodes[j].position;
          final dist = (a - b).distance;
          if (dist < minDist) minDist = dist;
        }
      }
      expect(minDist, greaterThanOrEqualTo(42.0));
    });

    test('findShortestPath reaches every Ring 2 class node in 7..10 steps and spatial hit-test resolves every node', () {
      final classNodes = tree.nodes
          .where((n) => n.kind == ConstellationNodeKind.classUnlock)
          .toList();
      expect(classNodes.length, 8);
      for (final node in classNodes) {
        expect(node.ring, 2);
        expect(node.cost, 10);
        final path = tree.findShortestPath(const {0}, node.id);
        expect(path, isNotEmpty);
        expect(path.last, node.id);
        expect(path.contains(0), isFalse);
        expect(path.length, inInclusiveRange(7, 10));

        // Every step must be connected sequentially starting adjacent to root 0.
        final unlocked = <int>{0};
        for (final step in path) {
          expect(tree.isAdjacentToUnlocked(unlocked, step), isTrue);
          unlocked.add(step);
        }
      }

      // Spatial grid O(1) hit-test locates every node precisely.
      for (final node in tree.nodes) {
        expect(tree.findNearestNode(node.position, 24.0)?.id, node.id);
        expect(
          tree.findNearestNode(node.position + const Offset(8, -6), 24.0)?.id,
          node.id,
        );
      }
      expect(tree.findNearestNode(const Offset(5000, 5000), 24.0), isNull);
    });
  });
}
