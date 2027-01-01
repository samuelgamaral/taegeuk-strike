import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/models/constellation_catalog.dart';
import 'package:taegeuk_strike/models/constellation_tree.dart';
import 'package:taegeuk_strike/ui/constellation_modal.dart';

void _setPhoneLandscape(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 360);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('ConstellationModal renders at 800x360 with zero overflow, buys adjacent node & path, equips, and respecs', (tester) async {
    _setPhoneLandscape(tester);
    final tree = ConstellationTree.instance;
    final targetClass = HeroClassId.mestreTaegeuk;
    final classNodeId = tree.classNodeId(targetClass)!;
    final classNode = tree.nodeById(classNodeId)!;
    final relic = ConstellationCatalog.relics.firstWhere(
      (r) => r.slot == GearSlot.headgear,
    );
    final relicNodeId = tree.relicNodeId(relic.id)!;

    // Seed enough insignias to buy adjacent node 1, class path, and test respec.
    var meta = MetaProgress(
      insignias: 500,
      unlockedNodeIds: {0, relicNodeId},
    );
    final unlockedCalls = <int>[];
    final pathCalls = <int>[];
    var respecCount = 0;
    var closed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return ConstellationModal(
                meta: meta,
                tree: tree,
                onUnlockNode: (id) {
                  unlockedCalls.add(id);
                  final next = meta.unlockNode(id, tree: tree);
                  final ok = next.unlockedNodeIds.length > meta.unlockedNodeIds.length;
                  if (ok) setState(() => meta = next);
                  return ok;
                },
                onUnlockPath: (id) {
                  pathCalls.add(id);
                  final next = meta.unlockPath(id, tree: tree);
                  final ok = next.unlockedNodeIds.length > meta.unlockedNodeIds.length;
                  if (ok) setState(() => meta = next);
                  return ok;
                },
                onRespec: () {
                  respecCount++;
                  setState(() => meta = meta.respecTree(tree: tree));
                },
                onEquipClass: (cls) {
                  setState(() => meta = meta.equipClass(cls, tree: tree));
                },
                onEquipRelic: (slot, relicId) {
                  setState(() => meta = meta.equipRelic(slot, relicId, tree: tree));
                },
                onClose: () => closed = true,
              );
            },
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    expect(find.text('1/1000'), findsOneWidget);

    // Canvas occupies viewport below 44dp top bar (center ~400, 202 at initial zoom 0.55).
    final canvasFinder = find.byKey(const Key('constellation_canvas'));
    final canvasTopLeft = tester.getTopLeft(canvasFinder);
    final canvasSize = tester.getSize(canvasFinder);
    final canvasCenter = Offset(
      canvasTopLeft.dx + canvasSize.width * 0.5,
      canvasTopLeft.dy + canvasSize.height * 0.5,
    );

    // Select adjacent node id: 1 via world->screen transform at default zoom 0.55.
    final node1 = tree.nodeById(1)!;
    final node1Screen = canvasCenter + node1.position * 0.55;
    await tester.tapAt(node1Screen);
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('btn_buy_node')), findsOneWidget);

    await tester.tap(find.byKey(const Key('btn_buy_node')));
    await tester.pump(const Duration(milliseconds: 120));
    expect(unlockedCalls, [1]);
    expect(find.text('2/1000'), findsOneWidget);

    // Verify all filters & sector jump buttons work cleanly without overflow.
    for (final key in [
      'filter_available',
      'filter_classes',
      'filter_weapons',
      'filter_armors',
      'filter_visuals',
      'filter_all',
      'btn_sector_geon',
      'btn_sector_ri',
      'btn_sector_gam',
      'btn_sector_gon',
      'btn_sector_core',
      'btn_zoom_in',
      'btn_zoom_out',
    ]) {
      final finder = find.byKey(Key(key));
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull, reason: 'Overflow/error on $key');
    }

    // Jump to class sector & select distant class node programmatically by tapping
    // the exact centered screen position using the modal's helper.
    final modalState = tester.state<ConstellationModalState>(
      find.byType(ConstellationModal),
    );
    modalState.focusNodeForTesting(classNodeId);
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byKey(const Key('btn_buy_path')), findsOneWidget);

    await tester.tap(find.byKey(const Key('btn_buy_path')));
    await tester.pump(const Duration(milliseconds: 180));
    expect(pathCalls, [classNodeId]);
    expect(find.byKey(const Key('btn_equip_selected')), findsOneWidget);

    await tester.tap(find.byKey(const Key('btn_equip_selected')));
    await tester.pump(const Duration(milliseconds: 80));
    expect(meta.loadout.activeClassId, targetClass);

    // Open Aparência & Classes drawer, toggle Parado <-> Chute, equip unlocked relic.
    await tester.tap(find.byKey(const Key('btn_open_appearance')));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    expect(find.text('Aparência & Classes'), findsOneWidget);

    await tester.tap(find.text('Chute'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('Parado'));
    await tester.pump(const Duration(milliseconds: 80));

    // Tap the relic chip inside the drawer to equip it.
    final relicChip = find.byKey(Key('appearance_relic_${relic.id}'));
    if (relicChip.evaluate().isNotEmpty) {
      await tester.ensureVisible(relicChip);
      await tester.tap(relicChip);
      await tester.pump(const Duration(milliseconds: 80));
      expect(meta.loadout.headgearId, relic.id);
    }

    // Close drawer and verify Respec flow refunds 100% and resets to Aprendiz.
    await tester.tap(find.byKey(const Key('btn_close_appearance')));
    await tester.pump(const Duration(milliseconds: 80));

    final beforeRespecTotal = meta.insignias + meta.spentInsignias(tree: tree);
    await tester.tap(find.byKey(const Key('btn_respec_constellation')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('btn_confirm_respec')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_confirm_respec')));
    await tester.pump(const Duration(milliseconds: 100));

    expect(respecCount, 1);
    expect(meta.insignias, beforeRespecTotal);
    expect(meta.loadout.activeClassId, HeroClassId.aprendiz);
    expect(meta.totalUnlockedNodes, 0);

    // Close modal.
    await tester.tap(find.byKey(const Key('btn_close_constellation')));
    await tester.pump();
    expect(closed, isTrue);

    // Confirm spatial hit-test works at min zoom (0.22) and max zoom (1.85).
    expect(tree.findNearestNode(classNode.position, 24.0 / 0.22)?.id, isNotNull);
    expect(tree.findNearestNode(classNode.position, 24.0 / 1.85)?.id, classNodeId);
  });
}
