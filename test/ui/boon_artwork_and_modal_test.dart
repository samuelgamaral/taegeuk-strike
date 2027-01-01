import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taegeuk_strike/models/boon.dart';
import 'package:taegeuk_strike/ui/boon_artwork.dart';
import 'package:taegeuk_strike/ui/boon_modal.dart';
import 'package:taegeuk_strike/ui/hud_overlay.dart';

void main() {
  testWidgets('BoonArtwork renders all 16 BoonIds + goldFallback at 56px and compact 20px', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final id in BoonId.values) ...[
                  BoonArtwork(
                    boonId: id,
                    rarity: BoonRarity.rare,
                    phase: 0.0,
                    size: 56,
                  ),
                  BoonArtwork(
                    boonId: id,
                    rarity: BoonRarity.epic,
                    phase: 0.5,
                    size: 20,
                    compact: true,
                  ),
                ],
                const BoonArtwork(isGold: true, phase: 0.0, size: 56),
                const BoonArtwork(
                  isGold: true,
                  phase: 0.5,
                  size: 20,
                  compact: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    expect(find.byType(BoonArtwork), findsNWidgets(BoonId.values.length * 2 + 2));
  });

  testWidgets('BoonModal 800x360 cascade, selection burst, double-tap lock, and stamp', (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final offers = [
      const BoonOffer.newBoon(
        boonId: BoonId.chuteRelampago,
        rarity: BoonRarity.common,
      ),
      const BoonOffer.replaceSlot(
        boonId: BoonId.chamaDoDragao,
        replacedBoonId: BoonId.chuteRelampago,
        rarity: BoonRarity.rare,
        level: 2,
      ),
      const BoonOffer.goldFallback(bonusWon: 60),
    ];

    final selected = <BoonOffer>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BoonModal(
            offers: offers,
            trigram: Trigram.ri,
            onSelect: selected.add,
          ),
        ),
      ),
    );

    // Use pump(Duration) because ambient particles shimmer continuously.
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('boon_card_1')));
    await tester.pump(const Duration(milliseconds: 150));

    // At 150ms: still mid-burst, stamp visible, double-tap ignored.
    expect(selected, isEmpty);
    expect(find.text('TROCADO!'), findsOneWidget);

    await tester.tap(find.byKey(const Key('boon_card_0')));
    await tester.pump(const Duration(milliseconds: 220)); // 370ms total

    expect(selected, hasLength(1));
    expect(selected.single.boonId, BoonId.chamaDoDragao);
  });

  testWidgets('BoonModal skips celebration delay when disableAnimations is true', (tester) async {
    final offers = [
      const BoonOffer.newBoon(
        boonId: BoonId.ondaDeLotus,
        rarity: BoonRarity.epic,
      ),
    ];
    final selected = <BoonOffer>[];

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: BoonModal(
              offers: offers,
              trigram: Trigram.gam,
              onSelect: selected.add,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const Key('boon_card_0')));
    await tester.pump();
    expect(selected, hasLength(1));
  });

  testWidgets('BoonModal unmounting mid-burst does not throw', (tester) async {
    final offers = [
      const BoonOffer.newBoon(
        boonId: BoonId.muralhaDeJade,
        rarity: BoonRarity.common,
      ),
    ];
    var calls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BoonModal(
            offers: offers,
            trigram: Trigram.gon,
            onSelect: (_) => calls++,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 450));
    await tester.tap(find.byKey(const Key('boon_card_0')));
    await tester.pump(const Duration(milliseconds: 100));

    // Unmount mid-celebration.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(calls, 0);
  });

  testWidgets('ScrollUpgradeModal shows EVOLUÍDO! stamp and fires onSelectBoon after burst', (tester) async {
    final upgraded = <BoonId>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScrollUpgradeModal(
            ownedBoons: const [
              EquippedBoon(
                id: BoonId.tornadoSolar,
                rarity: BoonRarity.epic,
                level: 2,
              ),
              EquippedBoon(
                id: BoonId.fluxoSereno,
                rarity: BoonRarity.rare,
                level: 1,
              ),
            ],
            onSelectBoon: upgraded.add,
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('scroll_card_0')));
    await tester.pump(const Duration(milliseconds: 150));

    expect(upgraded, isEmpty);
    expect(find.text('EVOLUÍDO!'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 220));
    expect(upgraded, [BoonId.tornadoSolar]);
  });

  testWidgets('BoonCelebrationBanner renders title and artwork cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: BoonCelebrationBanner(
              data: BoonCelebrationData(
                boonId: BoonId.chuteRelampago,
                title: 'Chute Relâmpago',
                subtitle: 'NV.1 · RARO',
                accentColor: Color(0xFFF2B705),
                rarity: BoonRarity.rare,
                level: 1,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.takeException(), isNull);
    expect(find.text('Chute Relâmpago'), findsOneWidget);
    expect(find.byType(BoonArtwork), findsOneWidget);
  });
}
