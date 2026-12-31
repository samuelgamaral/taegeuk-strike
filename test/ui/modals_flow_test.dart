import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taegeuk_strike/game/taegeuk_game.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/models/boon.dart';
import 'package:taegeuk_strike/models/run_state.dart';
import 'package:taegeuk_strike/ui/boon_modal.dart';
import 'package:taegeuk_strike/ui/dojang_modals.dart';
import 'package:taegeuk_strike/ui/hud_overlay.dart';
import 'package:taegeuk_strike/ui/title_overlay.dart';

Widget _wrapApp(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PT-BR modals flow & compact landscape safety (800x360)', () {
    testWidgets(
      'BoonModal renders 3 PT-BR cards with trigram symbol, slot badge, rarity, and fires onSelect',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const offers = [
          BoonOffer.newBoon(
            boonId: BoonId.chuteRelampago,
            rarity: BoonRarity.rare,
          ),
          BoonOffer.replaceSlot(
            boonId: BoonId.passoDoTrovao,
            replacedBoonId: BoonId.rastroIncandescente,
            rarity: BoonRarity.epic,
            level: 2,
          ),
          BoonOffer.upgradeOwned(
            boonId: BoonId.ventoCeleste,
            rarity: BoonRarity.common,
            level: 2,
          ),
        ];

        BoonOffer? selected;
        await tester.pumpWidget(
          _wrapApp(
            BoonModal(
              trigram: Trigram.geon,
              offers: offers,
              onSelect: (offer) => selected = offer,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('☰'), findsWidgets);
        expect(find.text('Chute Relâmpago'), findsOneWidget);
        expect(find.text('Passo do Trovão'), findsOneWidget);
        expect(find.text('Vento Celeste'), findsOneWidget);
        expect(find.text('Chute'), findsOneWidget);
        expect(find.text('Dash'), findsOneWidget);
        expect(find.text('Passivo'), findsOneWidget);
        expect(find.text('Raro'), findsOneWidget);
        expect(find.text('Épico'), findsOneWidget);
        expect(find.text('Comum'), findsOneWidget);
        expect(find.textContaining('Substituir'), findsOneWidget);
        expect(find.textContaining('Aprimorar'), findsOneWidget);

        await tester.tap(find.byKey(const Key('boon_card_1')));
        await tester.pump();
        expect(selected, same(offers[1]));
      },
    );

    testWidgets(
      'AltarModal buys Passo Duplo, deducts Insígnias, and updates Faixa Branca to Faixa Amarela',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var meta = MetaProgress(insignias: 40);

        await tester.pumpWidget(
          _wrapApp(
            StatefulBuilder(
              builder: (context, setState) {
                return AltarModal(
                  meta: meta,
                  onBuyUpgrade: (id) {
                    setState(() {
                      meta = meta.buyUpgrade(id);
                    });
                  },
                  onClose: () {},
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Faixa Branca'), findsOneWidget);
        expect(find.textContaining('40'), findsWidgets);

        await tester.tap(find.byKey(const Key('altar_buy_passoDuplo')));
        await tester.pumpAndSettle();

        expect(meta.insignias, 15);
        expect(meta.levelOf(AltarUpgradeId.passoDuplo), 1);
        expect(find.text('Faixa Amarela'), findsOneWidget);
        expect(find.textContaining('15'), findsWidgets);
      },
    );

    testWidgets(
      'TitleOverlay shows Continuar Run (Sala 4/9) only when hasSavedRun is true',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var continued = false;
        var abandoned = false;
        var enteredDojang = false;

        await tester.pumpWidget(
          _wrapApp(
            TitleOverlay(
              hasSavedRun: true,
              savedRunRoomIndex: 4,
              onEnterDojang: () => enteredDojang = true,
              onContinueRun: () => continued = true,
              onAbandonRun: () => abandoned = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('TAEGEUK STRIKE'), findsOneWidget);
        expect(find.text('Continuar Run (Sala 4/9)'), findsOneWidget);
        expect(find.text('Abandonar Run'), findsOneWidget);
        expect(find.text('Entrar no Dojang'), findsOneWidget);

        await tester.tap(find.text('Continuar Run (Sala 4/9)'));
        await tester.tap(find.text('Abandonar Run'));
        await tester.tap(find.text('Entrar no Dojang'));
        expect(continued, isTrue);
        expect(abandoned, isTrue);
        expect(enteredDojang, isTrue);

        // Hidden when hasSavedRun == false.
        await tester.pumpWidget(
          _wrapApp(
            TitleOverlay(
              hasSavedRun: false,
              onEnterDojang: () {},
              onContinueRun: () {},
              onAbandonRun: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Continuar Run'), findsNothing);
        expect(find.text('Abandonar Run'), findsNothing);
        expect(find.text('Entrar no Dojang'), findsOneWidget);
      },
    );

    testWidgets(
      'MerchantModal, RecordsModal, PauseModal, and RunSummaryModal fit 800x360 cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final items = [
          const ShopItem(
            id: 'tea_1',
            kind: ShopItemKind.healTea,
            title: 'Chá de Cura',
            description: 'Restaura 40% de Vida.',
            priceWon: 35,
          ),
          const ShopItem(
            id: 'boon_1',
            kind: ShopItemKind.trigramBoon,
            title: 'Bênção de Gam',
            description: 'Receba uma bênção de água.',
            priceWon: 75,
            trigram: Trigram.gam,
          ),
        ];

        ShopItem? bought;
        await tester.pumpWidget(
          _wrapApp(
            MerchantModal(
              items: items,
              won: 50,
              onBuyItem: (item) => bought = item,
              onClose: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('shop_buy_tea_1')));
        expect(bought, same(items[0]));
        // Expensive item disabled.
        await tester.tap(find.byKey(const Key('shop_buy_boon_1')));
        expect(bought, same(items[0]));

        final meta = MetaProgress(
          totalRuns: 5,
          totalWins: 2,
          bestRoom: 9,
          bestClearSeconds: 312.0,
        );
        await tester.pumpWidget(
          _wrapApp(RecordsModal(meta: meta, onClose: () {})),
        );
        await tester.pumpAndSettle();
        expect(find.text('Quadro de Recordes'), findsOneWidget);
        expect(find.text('05:12'), findsOneWidget);

        final hud = HudSnapshot(
          inDojang: false,
          hasSavedRun: true,
          savedRunRoomIndex: 3,
          hp: 80,
          maxHp: 100,
          shield: 10,
          revivesLeft: 1,
          dashCharges: 2,
          maxDashCharges: 2,
          dashRechargeProgress: 0.0,
          kiCharges: 2,
          maxKiCharges: 2,
          kiRechargeProgress: 0.0,
          specialCooldown: 0.0,
          specialCooldownDuration: 2.2,
          furyGauge: 50.0,
          isCounterReady: false,
          roomIndex: 3,
          totalRooms: 9,
          actNumber: 1,
          biome: Biome.hanokCourtyard,
          roomType: RoomType.miniBoss,
          roomCleared: false,
          won: 42,
          pendingInsignias: 15,
          totalInsignias: 20,
          beltRank: BeltRank.yellow,
          totalUpgradeRanks: 1,
          boons: const [
            EquippedBoon(
              id: BoonId.mareGelida,
              rarity: BoonRarity.rare,
              level: 2,
            ),
          ],
          meta: meta,
          elapsedSeconds: 95.0,
          enemiesRemaining: 1,
          isPaused: true,
          sfxEnabled: true,
          musicEnabled: true,
          hapticsEnabled: false,
        );

        bool? lastSfx;
        await tester.pumpWidget(
          _wrapApp(
            PauseModal(
              hud: hud,
              onResume: () {},
              onRestartRun: () {},
              onReturnToDojang: () {},
              onUpdateSettings: ({sfx, music, haptics}) => lastSfx = sfx,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pausa'), findsOneWidget);
        expect(find.text('Maré Gélida'), findsOneWidget);
        expect(find.text('LIG.'), findsNWidgets(2));
        expect(find.text('DESL.'), findsOneWidget);
        expect(find.text('ON'), findsNothing);
        expect(find.text('OFF'), findsNothing);
        await tester.tap(find.byKey(const Key('toggle_sfx')));
        expect(lastSfx, isFalse);

        final summary = RunSummaryData(
          victory: true,
          roomsCleared: 9,
          totalRooms: 9,
          enemiesDefeated: 48,
          elapsedSeconds: 312.0,
          insigniasEarned: 85,
          wonCollected: 210,
          newBestRoom: true,
          newBestTime: true,
          beltRank: BeltRank.yellow,
          boons: const [
            EquippedBoon(id: BoonId.chuteRelampago, rarity: BoonRarity.epic),
          ],
        );
        await tester.pumpWidget(
          _wrapApp(
            RunSummaryModal(
              summary: summary,
              onReturnToDojang: () {},
              onNewRun: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Vitória!'), findsOneWidget);
        expect(find.textContaining('+85'), findsWidgets);
        expect(find.text('Chute Relâmpago'), findsOneWidget);

        // ScrollUpgradeModal & HudOverlay with boss banner + toast at 800x360.
        BoonId? upgraded;
        await tester.pumpWidget(
          _wrapApp(
            ScrollUpgradeModal(
              ownedBoons: const [
                EquippedBoon(id: BoonId.chamaDoDragao, rarity: BoonRarity.rare),
                EquippedBoon(id: BoonId.mareGelida, rarity: BoonRarity.common),
                EquippedBoon(
                  id: BoonId.forcaDaRocha,
                  rarity: BoonRarity.epic,
                  level: 2,
                ),
              ],
              onSelectBoon: (id) => upgraded = id,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pergaminho de Técnica'), findsOneWidget);
        await tester.tap(find.byKey(const Key('scroll_card_0')));
        expect(upgraded, BoonId.chamaDoDragao);

        var paused = false;
        final bossHud = HudSnapshot(
          inDojang: false,
          hasSavedRun: false,
          hp: 95,
          maxHp: 130,
          shield: 15,
          revivesLeft: 2,
          dashCharges: 2,
          maxDashCharges: 3,
          dashRechargeProgress: 0.5,
          kiCharges: 1,
          maxKiCharges: 2,
          kiRechargeProgress: 0.3,
          specialCooldown: 1.2,
          specialCooldownDuration: 2.2,
          furyGauge: 100.0,
          isCounterReady: true,
          roomIndex: 9,
          totalRooms: 9,
          actNumber: 3,
          biome: Biome.mountainTemple,
          roomType: RoomType.finalBoss,
          roomCleared: false,
          won: 180,
          pendingInsignias: 42,
          totalInsignias: 90,
          beltRank: BeltRank.black,
          totalUpgradeRanks: 11,
          bossName: 'Grão-Mestre Baekho',
          bossHp: 420,
          bossMaxHp: 900,
          bossPhase: 2,
          toastMessage: 'Ato III · Templo da Montanha',
          meta: meta,
          elapsedSeconds: 240.0,
          enemiesRemaining: 1,
          isPaused: false,
          sfxEnabled: true,
          musicEnabled: true,
          hapticsEnabled: true,
        );
        await tester.pumpWidget(
          _wrapApp(HudOverlay(hud: bossHud, onPause: () => paused = true)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Grão-Mestre Baekho'), findsOneWidget);
        expect(find.text('Faixa Preta'), findsOneWidget);
        expect(find.text('CONTRA!'), findsOneWidget);
        await tester.tap(find.byKey(const Key('btn_pause')));
        expect(paused, isTrue);
      },
    );

    testWidgets(
      'HudOverlay HP/Shield bar handles full HP, zero HP, and shielded scaling cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final meta = MetaProgress.initial();

        HudSnapshot makeHud({
          required int hp,
          required int maxHp,
          required int shield,
        }) {
          return HudSnapshot(
            inDojang: false,
            hasSavedRun: false,
            hp: hp,
            maxHp: maxHp,
            shield: shield,
            revivesLeft: 0,
            dashCharges: 1,
            maxDashCharges: 1,
            dashRechargeProgress: 0.0,
            kiCharges: 2,
            maxKiCharges: 2,
            kiRechargeProgress: 0.0,
            specialCooldown: 0.0,
            specialCooldownDuration: 2.2,
            furyGauge: 0.0,
            isCounterReady: false,
            roomIndex: 1,
            totalRooms: 9,
            actNumber: 1,
            biome: Biome.hanokCourtyard,
            roomType: RoomType.combat,
            roomCleared: false,
            won: 0,
            pendingInsignias: 0,
            totalInsignias: 0,
            beltRank: BeltRank.white,
            totalUpgradeRanks: 0,
            meta: meta,
            elapsedSeconds: 0.0,
            enemiesRemaining: 3,
            isPaused: false,
            sfxEnabled: true,
            musicEnabled: true,
            hapticsEnabled: true,
          );
        }

        // 1) Full HP (100/100, shield 0): must not throw Flexible(flex: 0) error and must fill full track.
        await tester.pumpWidget(
          _wrapApp(
            HudOverlay(
              hud: makeHud(hp: 100, maxHp: 100, shield: 0),
              onPause: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final fullTrackW =
            tester.getSize(find.byKey(const Key('hud_hp_track'))).width - 2.0;
        expect(
          tester.getSize(find.byKey(const Key('hud_hp_fill'))).width,
          closeTo(fullTrackW, 0.5),
        );
        expect(find.byKey(const Key('hud_shield_fill')), findsNothing);

        // 2) Zero HP (0/100, shield 0): empty bar cleanly with zero errors.
        await tester.pumpWidget(
          _wrapApp(
            HudOverlay(
              hud: makeHud(hp: 0, maxHp: 100, shield: 0),
              onPause: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('hud_hp_fill')), findsNothing);
        expect(find.byKey(const Key('hud_shield_fill')), findsNothing);

        // 3) Half HP + equal Shield (50/100, shield 50): HP=50%, combined=100%.
        await tester.pumpWidget(
          _wrapApp(
            HudOverlay(
              hud: makeHud(hp: 50, maxHp: 100, shield: 50),
              onPause: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byKey(const Key('hud_hp_fill'))).width,
          closeTo(fullTrackW * 0.5, 0.5),
        );
        expect(
          tester.getSize(find.byKey(const Key('hud_shield_fill'))).width,
          closeTo(fullTrackW, 0.5),
        );

        // 4) Full HP + Shield overflow (100/100, shield 20): scaled cleanly against 120 pool.
        await tester.pumpWidget(
          _wrapApp(
            HudOverlay(
              hud: makeHud(hp: 100, maxHp: 100, shield: 20),
              onPause: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byKey(const Key('hud_hp_fill'))).width,
          closeTo(fullTrackW * (100 / 120), 0.8),
        );
        expect(
          tester.getSize(find.byKey(const Key('hud_shield_fill'))).width,
          closeTo(fullTrackW, 0.5),
        );
      },
    );
  });
}
